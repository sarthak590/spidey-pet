import CoreGraphics
import Foundation
import SpideyCore

@main
@MainActor
struct SpideyCoreSelfTest {
    private static var passed = 0

    private static func check(_ condition: Bool, _ label: String) {
        if condition {
            passed += 1
            print("  [PASS] \(label)")
        } else {
            fputs("  [FAIL] \(label)\n", stderr)
            exit(1)
        }
    }

    static func main() throws {
        print("=== Running SpideyCore Self-Tests ===")
        try testContextProviderAndNotesRAG()
        try testThinkingMusicResolution()
        testOllamaStreamLineParser()
        testPetBehaviorEngine()
        print("\nALL \(passed) SPIDEYCORE CHECKS PASSED!")
    }

    private static func testContextProviderAndNotesRAG() throws {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("spidey-test-\(UUID().uuidString)", isDirectory: true)
        let notesDir = tmp.appendingPathComponent("notes", isDirectory: true)
        try FileManager.default.createDirectory(at: notesDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        try "# Comment\nName: Peter\nMachine: Apple M4 Mac\n"
            .write(to: tmp.appendingPathComponent("profile.md"), atomically: true, encoding: .utf8)
        try """
        ## Coding Ritual
        Grab a hot chai before deep coding sessions and stretch every hour.

        ## Grocery List
        Buy milk, apples, and bread on Saturday morning.
        """.write(to: notesDir.appendingPathComponent("rituals.md"), atomically: true, encoding: .utf8)

        let provider = ContextProvider(personalDataDir: tmp)
        let snapshot = provider.buildSnapshot(
            for: "What is my coding ritual?",
            activeApp: "Xcode",
            batteryOverride: "85% (Charging)"
        )

        check(snapshot.profileSummary.contains("Name=Peter"), "Parses Name from profile.md")
        check(snapshot.profileSummary.contains("Machine=Apple M4 Mac"), "Parses Machine from profile.md")
        check(snapshot.matchedNotes.count == 1, "Matches only relevant note chunk")
        check(snapshot.matchedNotes.first?.text.contains("hot chai") == true, "Retrieves exact coding ritual snippet")
        check(snapshot.formattedBlock().contains("ActiveApp=Xcode"), "Includes active app in [LIVE CONTEXT]")
    }

    private static func testThinkingMusicResolution() throws {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("spidey-music-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        // Matches thinking.mp3 first
        let thinking = tmp.appendingPathComponent("thinking.mp3")
        try Data([0x49, 0x44, 0x33]).write(to: thinking)
        check(
            ProjectPaths.thinkingMusicURL(personalDataDir: tmp).standardizedFileURL == thinking.standardizedFileURL,
            "Resolves personal_data/thinking.mp3"
        )

        // Falls back cleanly to personal_data/spidey_music.mp3 if thinking.mp3 isn't present
        try FileManager.default.removeItem(at: thinking)
        let spideyMp3 = tmp.appendingPathComponent("spidey_music.mp3")
        try Data([0x49, 0x44, 0x33]).write(to: spideyMp3)
        check(
            ProjectPaths.thinkingMusicURL(personalDataDir: tmp).standardizedFileURL == spideyMp3.standardizedFileURL,
            "Falls back to personal_data/spidey_music.mp3"
        )
    }

    private static func testOllamaStreamLineParser() {
        let tokenLine = #"{"model":"spidey-llama","message":{"role":"assistant","content":"Thwip! "},"done":false}"#
        let parsed = OllamaClient.parseStreamLine(tokenLine)
        check(parsed == OllamaStreamChunk(content: "Thwip! ", done: false), "Parses streamed token NDJSON")

        let doneLine = #"{"model":"spidey-llama","message":{"role":"assistant","content":""},"done":true}"#
        check(OllamaClient.parseStreamLine(doneLine) == OllamaStreamChunk(content: "", done: true), "Parses done=true NDJSON")
        check(OllamaClient.parseStreamLine("not-json") == nil, "Ignores malformed NDJSON lines safely")
    }

    private static func testPetBehaviorEngine() {
        let bounds = CGRect(x: 0, y: 0, width: 1200, height: 800)
        let engine = PetBehaviorEngine(petSize: CGSize(width: 144, height: 144), screenBounds: bounds)

        // Clicking opens chat -> Spidey stands completely still in .idle and does NOT move
        let posBeforeClick = engine.position
        engine.setChatOpen(true)
        engine.tick(dt: 2.0)
        check(engine.state == .idle && engine.position == posBeforeClick, "Stands still in .idle when chat is open")

        // Thinking while chat is open returns to standing .idle when done
        engine.setThinking(true)
        check(engine.state == .think, "Switches to .think while answering")
        engine.setThinking(false)
        check(engine.state == .idle, "Returns to standing .idle while chat stays open")
        engine.setChatOpen(false)

        // Sleeping stays asleep indefinitely until disturbed
        engine.napNow()
        for _ in 0..<200 { engine.tick(dt: 0.5) }
        check(engine.state == .nap, "Sleeps indefinitely until disturbed")
        engine.wakeUp()
        check(engine.state == .walkFloor, "Wakes up when disturbed")

        // Dragging to top snaps to upside-down ceiling hang (144x144)
        engine.beginDrag()
        engine.updateDrag(to: CGPoint(x: 500, y: 790))
        engine.endDrag()
        check(engine.state == .hangCeiling && engine.position.y == bounds.maxY - 144, "Snaps to upside-down ceiling hang")

        // Full-height wall climb reaches the top without turning back halfway
        engine.beginDrag()
        engine.updateDrag(to: CGPoint(x: 1190, y: 100))
        engine.endDrag()
        check(engine.state == .climbRight, "Starts climbing right wall")
        for _ in 0..<200 { engine.tick(dt: 0.1) }
        check(engine.state == .hangCeiling && engine.position.y == bounds.maxY - 144, "Climbs full screen height to ceiling")

        engine.togglePause()
        check(engine.isPaused && engine.state == .paused, "Pause freezes roaming cleanly")
    }
}
