import Foundation

public struct ChatMessage: Identifiable, Sendable, Equatable, Codable {
    public let id: UUID
    public let role: String // "system", "user", "assistant"
    public var content: String

    public init(id: UUID = UUID(), role: String, content: String) {
        self.id = id
        self.role = role
        self.content = content
    }
}

public struct OllamaStreamChunk: Sendable, Equatable {
    public let content: String
    public let done: Bool

    public init(content: String, done: Bool) {
        self.content = content
        self.done = done
    }
}

public enum OllamaClientError: Error, LocalizedError {
    case serverUnavailable
    case httpStatus(Int, String)
    case modelMissing(String)

    public var errorDescription: String? {
        switch self {
        case .serverUnavailable:
            return "Couldn't reach local Ollama at 127.0.0.1:11434. Is Ollama installed?"
        case .httpStatus(let code, let body):
            return "Ollama returned HTTP \(code): \(body)"
        case .modelMissing(let name):
            return "Model '\(name)' wasn't found in Ollama. Run ./finetune/export_to_ollama.sh first."
        }
    }
}

/// Async streaming HTTP client for local Ollama (`http://127.0.0.1:11434`).
/// Also quietly starts `ollama serve` in the background if not running so you
/// never have to open Terminal!
public actor OllamaClient {
    public let baseURL: URL
    public let modelName: String
    private let session: URLSession

    public init(
        baseURL: URL = URL(string: "http://127.0.0.1:11434")!,
        modelName: String = "spidey-llama"
    ) {
        self.baseURL = baseURL
        self.modelName = modelName

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 120
        config.timeoutIntervalForResource = 300
        self.session = URLSession(configuration: config)
    }

    /// Parse one NDJSON line emitted by Ollama's `/api/chat` stream.
    public static func parseStreamLine(_ line: String) -> OllamaStreamChunk? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let data = trimmed.data(using: .utf8) else {
            return nil
        }
        struct Payload: Decodable {
            struct Msg: Decodable { let content: String? }
            let message: Msg?
            let done: Bool?
        }
        guard let decoded = try? JSONDecoder().decode(Payload.self, from: data) else {
            return nil
        }
        return OllamaStreamChunk(
            content: decoded.message?.content ?? "",
            done: decoded.done ?? false
        )
    }

    /// Check if Ollama is alive and optionally whether `modelName` is available.
    public func checkHealth() async -> (serverUp: Bool, hasModel: Bool) {
        var req = URLRequest(url: baseURL.appendingPathComponent("api/tags"))
        req.timeoutInterval = 3.0
        do {
            let (data, resp) = try await session.data(for: req)
            guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return (false, false)
            }
            struct TagsResp: Decodable {
                struct Model: Decodable { let name: String }
                let models: [Model]?
            }
            let decoded = try? JSONDecoder().decode(TagsResp.self, from: data)
            let names = decoded?.models?.map(\.name) ?? []
            let found = names.contains { $0 == modelName || $0.hasPrefix("\(modelName):") }
            return (true, found)
        } catch {
            return (false, false)
        }
    }

    /// Ensure Ollama is running locally; if not, spawn `ollama serve` silently in the background.
    public func ensureServerRunning() async -> Bool {
        let initial = await checkHealth()
        if initial.serverUp { return true }

        // Try common macOS Ollama binary locations
        let candidates = [
            "/opt/homebrew/bin/ollama",
            "/usr/local/bin/ollama",
            "/Applications/Ollama.app/Contents/Resources/ollama",
        ]
        guard let binary = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
            return false
        }

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: binary)
        proc.arguments = ["serve"]
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        do {
            try proc.run()
        } catch {
            return false
        }

        // Poll briefly for up to 8 seconds until Ollama listens on 127.0.0.1:11434
        for _ in 0..<16 {
            try? await Task.sleep(nanoseconds: 500_000_000)
            if await checkHealth().serverUp {
                return true
            }
        }
        return false
    }

    /// Stream tokens from `POST /api/chat` one chunk at a time without blocking the UI thread.
    public func streamChat(
        systemPrompt: String,
        history: [ChatMessage],
        onToken: @Sendable (String) async -> Void
    ) async throws {
        let alive = await ensureServerRunning()
        guard alive else { throw OllamaClientError.serverUnavailable }

        struct WireMsg: Encodable {
            let role: String
            let content: String
        }
        struct ChatRequest: Encodable {
            let model: String
            let stream: Bool
            let messages: [WireMsg]
        }

        var wireMessages: [WireMsg] = [WireMsg(role: "system", content: systemPrompt)]
        for msg in history where msg.role == "user" || msg.role == "assistant" {
            wireMessages.append(WireMsg(role: msg.role, content: msg.content))
        }

        var request = URLRequest(url: baseURL.appendingPathComponent("api/chat"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(
            ChatRequest(model: modelName, stream: true, messages: wireMessages)
        )

        let (bytes, response) = try await session.bytes(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            var body = ""
            for try await line in bytes.lines { body += line }
            if http.statusCode == 404 {
                throw OllamaClientError.modelMissing(modelName)
            }
            throw OllamaClientError.httpStatus(http.statusCode, body)
        }

        for try await line in bytes.lines {
            try Task.checkCancellation()
            if let chunk = Self.parseStreamLine(line) {
                if !chunk.content.isEmpty {
                    await onToken(chunk.content)
                }
                if chunk.done {
                    break
                }
            }
        }
    }
}
