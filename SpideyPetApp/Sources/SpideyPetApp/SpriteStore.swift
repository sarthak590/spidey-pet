import AppKit
import Foundation
import SpideyCore

/// Preloads all 22 pixel-art PNG animation frames + app icon into memory once
/// so rendering stays silky-smooth with zero disk I/O per frame.
@MainActor
final class SpriteStore {
    static let shared = SpriteStore()

    private var cache: [String: NSImage] = [:]
    private(set) var appIcon: NSImage?

    private init() {
        loadAll()
    }

    func frame(animation: String, index: Int) -> NSImage? {
        cache["\(animation)_\(index)"] ?? cache["idle_0"]
    }

    private func loadAll() {
        let searchDirs = candidateSpriteDirectories()
        let anims: [(String, Int)] = [
            ("idle", 2), ("walk", 4), ("sit", 2), ("nap", 3),
            ("climb", 4), ("hang", 2), ("think", 3), ("drag", 2),
        ]

        for (name, count) in anims {
            for idx in 0..<count {
                let key = "\(name)_\(idx)"
                if let img = findImage(named: "\(key).png", in: searchDirs) {
                    cache[key] = img
                }
            }
        }

        // Load Spidey mask icon for Menu Bar & Chat header
        let iconDirs = searchDirs + searchDirs.map { $0.deletingLastPathComponent() }
        appIcon = findImage(named: "app_icon.png", in: iconDirs)
    }

    private func findImage(named filename: String, in dirs: [URL]) -> NSImage? {
        for dir in dirs {
            let url = dir.appendingPathComponent(filename)
            if FileManager.default.fileExists(atPath: url.path),
               let img = NSImage(contentsOf: url) {
                return img
            }
        }
        return nil
    }

    private func candidateSpriteDirectories() -> [URL] {
        var dirs: [URL] = []

        // 1. Packaged .app bundle Resources/Sprites/frames
        if let resURL = Bundle.main.resourceURL {
            dirs.append(resURL.appendingPathComponent("Sprites/frames", isDirectory: true))
            dirs.append(resURL.appendingPathComponent("Resources/Sprites/frames", isDirectory: true))
        }

        // 2. SwiftPM Bundle.module Resources/Sprites/frames
        if let modRes = Bundle.module.resourceURL {
            dirs.append(modRes.appendingPathComponent("Resources/Sprites/frames", isDirectory: true))
            dirs.append(modRes.appendingPathComponent("Sprites/frames", isDirectory: true))
        }

        // 3. Project root sprites/frames fallback
        let projectSprites = ProjectPaths.resolvePersonalDataDir()
            .deletingLastPathComponent()
            .appendingPathComponent("sprites/frames", isDirectory: true)
        dirs.append(projectSprites)

        return dirs
    }
}
