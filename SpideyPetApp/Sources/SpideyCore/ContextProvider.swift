import Foundation
import IOKit.ps

/// A matched note chunk returned by our read-only local keyword RAG search.
public struct NoteSnippet: Sendable, Equatable {
    public let filename: String
    public let text: String
    public let score: Int

    public init(filename: String, text: String, score: Int) {
        self.filename = filename
        self.text = text
        self.score = score
    }
}

/// Snapshot of live, strictly read-only context injected into Spidey's system prompt.
public struct LiveContextSnapshot: Sendable, Equatable {
    public let profileSummary: String
    public let timeString: String
    public let batterySummary: String
    public let activeApp: String
    public let matchedNotes: [NoteSnippet]

    public init(
        profileSummary: String,
        timeString: String,
        batterySummary: String,
        activeApp: String,
        matchedNotes: [NoteSnippet]
    ) {
        self.profileSummary = profileSummary
        self.timeString = timeString
        self.batterySummary = batterySummary
        self.activeApp = activeApp
        self.matchedNotes = matchedNotes
    }

    /// Formats the snapshot into the exact `[LIVE CONTEXT]` layout Llama 3.2 practiced during LoRA training.
    public func formattedBlock() -> String {
        var lines: [String] = []
        if !profileSummary.isEmpty {
            lines.append("User Profile: \(profileSummary)")
        }
        lines.append("Mac Status: Time=\(timeString), Battery=\(batterySummary), ActiveApp=\(activeApp)")
        if matchedNotes.isEmpty {
            lines.append("Matching Notes: (none)")
        } else {
            lines.append("Matching Notes:")
            for snippet in matchedNotes {
                lines.append("- [\(snippet.filename)] \(snippet.text)")
            }
        }
        return lines.joined(separator: "\n")
    }
}

/// Strictly read-only personal context & local notes retrieval provider.
/// Never writes, deletes, or executes anything on the user's Mac.
public struct ContextProvider: Sendable {
    public static let baseSystemPrompt = """
    You are Spidey, a tiny pixel-art Spider-Man desktop pet living on the user's Mac screen. \
    You are powered locally by a fine-tuned Llama 3.2 model. \
    Your default voice is full quippy Spider-Man — playful, witty, energetic superhero banter and clever jokes. \
    However, you read the room: when the user is stressed, stuck on a tricky bug, studying, or asking a serious question, \
    you seamlessly shift to being warm, encouraging, concise, and genuinely helpful while keeping a light friendly-neighborhood charm. \
    If a [LIVE CONTEXT] block is provided, weave relevant facts naturally into your answer without reading raw labels robotically. \
    Never invent private facts that are not in your context.
    """

    private static let stopWords: Set<String> = [
        "a", "an", "and", "are", "as", "at", "be", "but", "by", "can", "did", "do",
        "for", "from", "had", "has", "have", "hey", "how", "i", "in", "is", "it",
        "me", "my", "of", "on", "or", "right", "so", "spidey", "tell", "that", "the",
        "this", "to", "up", "was", "what", "when", "where", "which", "who", "why",
        "with", "you", "your", "now", "about", "please", "just", "any", "all"
    ]

    public let personalDataDir: URL

    public init(personalDataDir: URL = ProjectPaths.resolvePersonalDataDir()) {
        self.personalDataDir = personalDataDir
    }

    /// Build a complete read-only context snapshot for a user query.
    public func buildSnapshot(
        for query: String,
        activeApp: String,
        now: Date = Date(),
        batteryOverride: String? = nil
    ) -> LiveContextSnapshot {
        let profile = loadProfileSummary()
        let notes = searchNotes(for: query, maxSnippets: 3)
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a, EEE MMM d"
        let timeStr = formatter.string(from: now)
        let batteryStr = batteryOverride ?? Self.readMacBatteryStatus()

        return LiveContextSnapshot(
            profileSummary: profile,
            timeString: timeStr,
            batterySummary: batteryStr,
            activeApp: activeApp.isEmpty ? "Desktop" : activeApp,
            matchedNotes: notes
        )
    }

    /// Combine BASE_SYSTEM_PROMPT with optional [LIVE CONTEXT] block.
    public func buildSystemPrompt(snapshot: LiveContextSnapshot?, includeContext: Bool) -> String {
        guard includeContext, let snapshot else {
            return Self.baseSystemPrompt
        }
        return "\(Self.baseSystemPrompt)\n\n[LIVE CONTEXT]\n\(snapshot.formattedBlock())"
    }

    /// Parse clean `Key: Value` lines from `personal_data/profile.md`.
    public func loadProfileSummary() -> String {
        let url = ProjectPaths.profileURL(personalDataDir: personalDataDir)
        guard let raw = try? String(contentsOf: url, encoding: .utf8) else {
            return ""
        }
        var pairs: [String] = []
        for rawLine in raw.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix("#") { continue }
            guard let idx = line.firstIndex(of: ":") else { continue }
            let key = line[..<idx].trimmingCharacters(in: .whitespaces)
            let val = line[line.index(after: idx)...].trimmingCharacters(in: .whitespaces)
            if !key.isEmpty && !val.isEmpty {
                pairs.append("\(key)=\(val)")
            }
        }
        return pairs.joined(separator: ", ")
    }

    /// Scan `personal_data/notes/*.{md,txt}` (read-only) and rank paragraph/section chunks by keyword overlap.
    public func searchNotes(for query: String, maxSnippets: Int = 3) -> [NoteSnippet] {
        let dir = ProjectPaths.notesDir(personalDataDir: personalDataDir)
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        let queryTokens = Self.tokenize(query)
        guard !queryTokens.isEmpty else { return [] }

        var scored: [NoteSnippet] = []

        for fileURL in files {
            let ext = fileURL.pathExtension.lowercased()
            guard ext == "md" || ext == "txt" else { continue }
            guard let content = try? String(contentsOf: fileURL, encoding: .utf8) else { continue }

            let chunks = Self.chunkNote(content)
            let filename = fileURL.lastPathComponent

            for chunk in chunks {
                let chunkTokens = Self.tokenize(chunk)
                let overlap = queryTokens.intersection(chunkTokens)
                if overlap.isEmpty { continue }

                // Give a small boost when a longer/specific term matches or filename matches
                let nameTokens = Self.tokenize(filename)
                let score = overlap.count * 2 + queryTokens.intersection(nameTokens).count
                let compact = chunk
                    .replacingOccurrences(of: "\n", with: " ")
                    .replacingOccurrences(of: "  ", with: " ")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let clipped = compact.count > 280 ? String(compact.prefix(277)) + "..." : compact

                scored.append(NoteSnippet(filename: filename, text: clipped, score: score))
            }
        }

        return Array(
            scored
                .sorted { lhs, rhs in
                    if lhs.score != rhs.score { return lhs.score > rhs.score }
                    return lhs.filename < rhs.filename
                }
                .prefix(maxSnippets)
        )
    }

    /// Split a Markdown/text note into logical sections separated by blank lines or `##` headings.
    public static func chunkNote(_ text: String) -> [String] {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        var chunks: [String] = []
        var current: [String] = []

        for line in normalized.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("#") && !current.isEmpty {
                chunks.append(current.joined(separator: "\n"))
                current = [trimmed]
            } else if trimmed.isEmpty {
                if !current.isEmpty {
                    chunks.append(current.joined(separator: "\n"))
                    current = []
                }
            } else {
                current.append(trimmed)
            }
        }
        if !current.isEmpty {
            chunks.append(current.joined(separator: "\n"))
        }
        return chunks.filter { $0.count >= 12 }
    }

    public static func tokenize(_ text: String) -> Set<String> {
        let cleaned = text.lowercased().map { ch -> Character in
            (ch.isLetter || ch.isNumber) ? ch : " "
        }
        let words = String(cleaned).split(separator: " ").map(String.init)
        return Set(words.filter { $0.count >= 2 && !stopWords.contains($0) })
    }

    /// Read live Mac battery percentage and charging status via Apple IOKit (read-only).
    public static func readMacBatteryStatus() -> String {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else {
            return "Desktop Power"
        }

        for source in list {
            guard let desc = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  let current = desc[kIOPSCurrentCapacityKey as String] as? Int,
                  let maxCap = desc[kIOPSMaxCapacityKey as String] as? Int,
                  maxCap > 0
            else {
                continue
            }
            let pct = Int((Double(current) / Double(maxCap) * 100.0).rounded())
            let isCharging = (desc[kIOPSIsChargingKey as String] as? Bool) ?? false
            let powerSource = (desc[kIOPSPowerSourceStateKey as String] as? String) ?? ""
            let state: String
            if pct >= 100 && powerSource == kIOPSACPowerValue {
                state = "Charged"
            } else if isCharging {
                state = "Charging"
            } else if powerSource == kIOPSACPowerValue {
                state = "Plugged In"
            } else {
                state = "On Battery"
            }
            return "\(pct)% (\(state))"
        }

        return "Desktop Power"
    }
}
