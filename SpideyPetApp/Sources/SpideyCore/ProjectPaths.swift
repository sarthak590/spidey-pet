import Foundation

/// Resolves project & `personal_data/` paths cleanly whether launched via `swift run`,
/// tests, or the packaged `SpideyPet.app` bundle.
public enum ProjectPaths {
    public static var defaultProjectRoot: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Documents/developer/spidey-pet", isDirectory: true)
    }

    public static func resolvePersonalDataDir(
        bundleURL: URL = Bundle.main.bundleURL,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> URL {
        let fm = FileManager.default

        // 1. Explicit override via environment variable
        if let envRoot = environment["SPIDEY_PROJECT_DIR"], !envRoot.isEmpty {
            let candidate = URL(fileURLWithPath: envRoot, isDirectory: true)
                .appendingPathComponent("personal_data", isDirectory: true)
            if fm.fileExists(atPath: candidate.path) {
                return candidate
            }
        }

        // 2. Sibling `personal_data/` next to SpideyPet.app or walking up from bundle
        var cursor = bundleURL.standardizedFileURL
        for _ in 0..<6 {
            let candidate = cursor.appendingPathComponent("personal_data", isDirectory: true)
            if fm.fileExists(atPath: candidate.path) {
                return candidate
            }
            let parent = cursor.deletingLastPathComponent()
            if parent.path == cursor.path { break }
            cursor = parent
        }

        // 3. Current working directory check
        let cwdCandidate = URL(fileURLWithPath: fm.currentDirectoryPath, isDirectory: true)
            .appendingPathComponent("personal_data", isDirectory: true)
        if fm.fileExists(atPath: cwdCandidate.path) {
            return cwdCandidate
        }

        // 4. Known default project root
        return defaultProjectRoot.appendingPathComponent("personal_data", isDirectory: true)
    }

    public static func profileURL(personalDataDir: URL? = nil) -> URL {
        (personalDataDir ?? resolvePersonalDataDir()).appendingPathComponent("profile.md")
    }

    public static func notesDir(personalDataDir: URL? = nil) -> URL {
        (personalDataDir ?? resolvePersonalDataDir()).appendingPathComponent("notes", isDirectory: true)
    }

    public static func thinkingMusicURL(personalDataDir: URL? = nil) -> URL {
        let dir = personalDataDir ?? resolvePersonalDataDir()
        let candidates = [
            dir.appendingPathComponent("thinking.mp3"),
            dir.appendingPathComponent("spidey_music.mp3"),
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop/spidey_music.mp3"),
        ]
        for url in candidates where FileManager.default.fileExists(atPath: url.path) {
            return url
        }
        return candidates[0]
    }
}
