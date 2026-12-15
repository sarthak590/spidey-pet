import AVFoundation
import Foundation

/// Plays your custom thinking music (`personal_data/thinking.mp3`) smoothly on loop
/// whenever `spidey-llama` is generating an answer, and stops cleanly when done!
@MainActor
public final class ThinkingMusicPlayer: ObservableObject {
    @Published public var isEnabled: Bool = true {
        didSet {
            if !isEnabled {
                stop()
            }
        }
    }
    @Published public private(set) var isPlaying: Bool = false

    private var player: AVAudioPlayer?
    private let personalDataDir: URL

    public init(personalDataDir: URL = ProjectPaths.resolvePersonalDataDir()) {
        self.personalDataDir = personalDataDir
    }

    public var musicFileURL: URL {
        ProjectPaths.thinkingMusicURL(personalDataDir: personalDataDir)
    }

    public var hasMusicFile: Bool {
        FileManager.default.fileExists(atPath: musicFileURL.path)
    }

    /// Start looping `personal_data/thinking.mp3` from the beginning (if enabled & file exists).
    public func start() {
        guard isEnabled else { return }
        let url = musicFileURL
        guard FileManager.default.fileExists(atPath: url.path) else {
            isPlaying = false
            return
        }

        do {
            // Reload cleanly so swapping `personal_data/thinking.mp3` works without restarting the app
            let audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer.numberOfLoops = -1 // Loop smoothly until Ollama finishes
            audioPlayer.volume = 0.65
            audioPlayer.prepareToPlay()
            audioPlayer.play()
            self.player = audioPlayer
            self.isPlaying = true
        } catch {
            self.player = nil
            self.isPlaying = false
        }
    }

    /// Stop playback immediately and rewind for next time.
    public func stop() {
        player?.stop()
        player?.currentTime = 0
        player = nil
        isPlaying = false
    }

    public func toggleEnabled() {
        isEnabled.toggle()
    }
}
