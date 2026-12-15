import Foundation
import SpideyCore

/// Coordinates chat history, read-only live context, Ollama streaming,
/// Spidey-Sense thinking animation, and `personal_data/thinking.mp3` playback.
@MainActor
final class ChatViewModel: ObservableObject {
    @Published var messages: [ChatMessage] = [
        ChatMessage(
            role: "assistant",
            content: "Thwip! Friendly neighborhood Spidey here — running 100% locally on your Mac. Click me anytime for quips, coding help, or notes lookup!"
        )
    ]
    @Published var draftText: String = ""
    @Published var isStreaming: Bool = false
    @Published var includeLiveContext: Bool = true
    @Published var ollamaReady: Bool = false
    @Published var statusLine: String = "Checking local Ollama..."
    @Published var lastSnapshot: LiveContextSnapshot?

    let musicPlayer: ThinkingMusicPlayer
    let engine: PetBehaviorEngine
    private let ollamaClient: OllamaClient
    private let contextProvider: ContextProvider
    private let activeAppProvider: () -> String
    private var streamTask: Task<Void, Never>?

    init(
        engine: PetBehaviorEngine,
        musicPlayer: ThinkingMusicPlayer,
        ollamaClient: OllamaClient = OllamaClient(),
        contextProvider: ContextProvider = ContextProvider(),
        activeAppProvider: @escaping () -> String
    ) {
        self.engine = engine
        self.musicPlayer = musicPlayer
        self.ollamaClient = ollamaClient
        self.contextProvider = contextProvider
        self.activeAppProvider = activeAppProvider
    }

    func warmUpOllama() {
        Task {
            statusLine = "Connecting to local Ollama..."
            let ok = await ollamaClient.ensureServerRunning()
            guard ok else {
                ollamaReady = false
                statusLine = "Ollama offline"
                return
            }
            let health = await ollamaClient.checkHealth()
            ollamaReady = health.serverUp && health.hasModel
            if health.hasModel {
                statusLine = "spidey-llama ready"
            } else {
                statusLine = "Model 'spidey-llama' missing"
            }
        }
    }

    func sendCurrentDraft() {
        let prompt = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty, !isStreaming else { return }
        draftText = ""
        send(prompt: prompt)
    }

    func send(prompt: String) {
        cancelGeneration()

        // Append user message and a placeholder assistant message we will stream into
        messages.append(ChatMessage(role: "user", content: prompt))
        let assistantId = UUID()
        messages.append(ChatMessage(id: assistantId, role: "assistant", content: ""))

        // Gather fresh read-only Mac context + personal notes
        let snapshot = contextProvider.buildSnapshot(for: prompt, activeApp: activeAppProvider())
        lastSnapshot = snapshot
        let systemPrompt = contextProvider.buildSystemPrompt(
            snapshot: snapshot,
            includeContext: includeLiveContext
        )

        // Keep last 10 turns so context stays snappy on Llama 3.2 3B
        let historyWindow = Array(messages.dropLast().suffix(10))

        isStreaming = true
        statusLine = musicPlayer.isEnabled && musicPlayer.hasMusicFile
            ? "Spidey-Sense tingling... 🎵"
            : "Spidey-Sense tingling..."

        // Sync animation + custom thinking music (`personal_data/thinking.mp3`)!
        engine.setThinking(true)
        musicPlayer.start()

        streamTask = Task { [weak self] in
            guard let self else { return }
            defer {
                self.musicPlayer.stop()
                self.engine.setThinking(false)
                self.isStreaming = false
                if self.ollamaReady {
                    self.statusLine = "spidey-llama ready"
                }
            }

            do {
                try await self.ollamaClient.streamChat(
                    systemPrompt: systemPrompt,
                    history: historyWindow
                ) { token in
                    await MainActor.run {
                        if let idx = self.messages.firstIndex(where: { $0.id == assistantId }) {
                            self.messages[idx].content += token
                        }
                    }
                }
                self.ollamaReady = true
            } catch is CancellationError {
                if let idx = self.messages.firstIndex(where: { $0.id == assistantId }),
                   self.messages[idx].content.isEmpty {
                    self.messages[idx].content = "(Paused — click anytime to ask again!)"
                }
            } catch {
                if let idx = self.messages.firstIndex(where: { $0.id == assistantId }) {
                    self.messages[idx].content = "Whoa, hit a web snag: \(error.localizedDescription)"
                }
                self.statusLine = "Check Ollama"
            }
        }
    }

    func cancelGeneration() {
        streamTask?.cancel()
        streamTask = nil
        musicPlayer.stop()
        engine.setThinking(false)
        isStreaming = false
    }

    func clearChat() {
        cancelGeneration()
        messages = [
            ChatMessage(
                role: "assistant",
                content: "Fresh web, clean slate! What's on your mind?"
            )
        ]
    }
}
