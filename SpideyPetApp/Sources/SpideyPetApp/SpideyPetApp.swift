import AppKit
import SpideyCore
import SwiftUI

/// Custom NSPanel that can accept keyboard focus when clicked (so typing works
/// immediately in our cloudy Spidey-Sense floating chat bubble!).
final class FloatingChatPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@main
@MainActor
final class SpideyPetAppMain: NSObject, NSApplicationDelegate {
    private var petWindow: NSPanel!
    private var chatPanel: FloatingChatPanel!
    private var statusItem: NSStatusItem!
    private var tickTimer: Timer?

    // 2x larger crisp pixel-art Spidey (144x144 = exact 6x integer scale of 24x24!)
    private let engine = PetBehaviorEngine(
        petSize: CGSize(width: 144, height: 144),
        screenBounds: NSScreen.main?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
    )
    private let musicPlayer = ThinkingMusicPlayer()
    private var chatViewModel: ChatViewModel!
    private var lastActiveAppName: String = "Desktop"
    private var isPetVisible: Bool = true
    private var lastTickDate: Date = Date()

    static func main() {
        let app = NSApplication.shared
        let delegate = SpideyPetAppMain()
        app.delegate = delegate
        app.setActivationPolicy(.accessory) // Menu-bar accessory (no Dock clutter)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        chatViewModel = ChatViewModel(
            engine: engine,
            musicPlayer: musicPlayer,
            activeAppProvider: { [weak self] in self?.lastActiveAppName ?? "Desktop" }
        )

        setupActiveAppObserver()
        setupPetWindow()
        setupChatPanel()
        setupMenuBar()
        startBehaviorLoop()

        // Silently verify / auto-start Ollama so you never have to touch Terminal
        chatViewModel.warmUpOllama()
    }

    func applicationWillTerminate(_ notification: Notification) {
        tickTimer?.invalidate()
        musicPlayer.stop()
    }

    // MARK: - Active App Tracking (Read-Only)

    private func setupActiveAppObserver() {
        if let front = NSWorkspace.shared.frontmostApplication,
           front.bundleIdentifier != Bundle.main.bundleIdentifier,
           let name = front.localizedName {
            lastActiveAppName = name
        }

        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  let name = app.localizedName
            else { return }
            let myPID = ProcessInfo.processInfo.processIdentifier
            if app.processIdentifier != myPID {
                Task { @MainActor [weak self] in
                    self?.lastActiveAppName = name
                }
            }
        }
    }

    // MARK: - Transparent Floating Pet Window

    private func setupPetWindow() {
        let initialFrame = NSRect(origin: engine.position, size: engine.petSize)
        let panel = NSPanel(
            contentRect: initialFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.ignoresMouseEvents = false

        let container = NSView(frame: NSRect(origin: .zero, size: engine.petSize))
        container.wantsLayer = true
        container.layer?.backgroundColor = NSColor.clear.cgColor

        let hosting = NSHostingView(rootView: PetSpriteView(engine: engine, musicPlayer: musicPlayer))
        hosting.frame = container.bounds
        hosting.autoresizingMask = [.width, .height]
        container.addSubview(hosting)

        let overlay = PetInteractionOverlayView(frame: container.bounds)
        overlay.autoresizingMask = [.width, .height]
        overlay.onPointerDown = { [weak self] in
            // Freeze Spidey immediately on mouseDown so clicking NEVER makes him move!
            self?.engine.setPointerHeld(true)
        }
        overlay.onPointerUpWithoutDrag = { [weak self] in
            guard let self else { return }
            self.engine.setPointerHeld(false)
            self.toggleChatPanel()
        }
        overlay.onBeginDrag = { [weak self] in
            self?.engine.beginDrag()
        }
        overlay.onDragTo = { [weak self] pt in
            guard let self else { return }
            self.engine.updateDrag(to: pt)
            self.petWindow.setFrameOrigin(self.engine.position)
            if self.chatPanel.isVisible {
                self.positionChatPanelNearPet()
            }
        }
        overlay.onEndDrag = { [weak self] in
            guard let self else { return }
            self.engine.endDrag()
            self.petWindow.setFrameOrigin(self.engine.position)
        }
        overlay.contextMenuProvider = { [weak self] in
            self?.buildContextMenu() ?? NSMenu()
        }
        container.addSubview(overlay)

        panel.contentView = container
        panel.orderFrontRegardless()
        self.petWindow = panel
    }

    // MARK: - Cloudy Spidey-Sense Chat Bubble

    private func setupChatPanel() {
        let size = NSSize(width: ChatPanelView.panelWidth, height: ChatPanelView.panelHeight)
        let panel = FloatingChatPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true

        let chatView = ChatPanelView(
            viewModel: chatViewModel,
            musicPlayer: musicPlayer,
            onClose: { [weak self] in self?.hideChatPanel() },
            onOpenProfile: { [weak self] in self?.openProfileFile() }
        )
        let hosting = NSHostingView(rootView: chatView)
        hosting.frame = NSRect(origin: .zero, size: size)
        panel.contentView = hosting
        self.chatPanel = panel
    }

    private func toggleChatPanel() {
        if chatPanel.isVisible {
            hideChatPanel()
        } else {
            showChatPanel()
        }
    }

    private func showChatPanel() {
        // Stand completely still facing you while chat is open (never run away!)
        engine.setChatOpen(true)
        positionChatPanelNearPet()
        NSApp.activate(ignoringOtherApps: true)
        chatPanel.makeKeyAndOrderFront(nil)
    }

    private func hideChatPanel() {
        chatPanel.orderOut(nil)
        engine.setChatOpen(false)
    }

    /// Anchor the cloudy chat bubble cleanly beside Spidey without clipping off-screen.
    private func positionChatPanelNearPet() {
        let bounds = currentScreenVisibleFrame()
        let petFrame = petWindow.frame
        let bubbleSize = chatPanel.frame.size
        let margin: CGFloat = 4

        var x = petFrame.midX - bubbleSize.width / 2
        var y = petFrame.maxY - 12

        if y + bubbleSize.height > bounds.maxY - margin {
            y = petFrame.minY - bubbleSize.height + 12
        }

        if petFrame.minX <= bounds.minX + 24 {
            x = petFrame.maxX - 10
            y = petFrame.midY - bubbleSize.height / 2
        } else if petFrame.maxX >= bounds.maxX - 24 {
            x = petFrame.minX - bubbleSize.width + 10
            y = petFrame.midY - bubbleSize.height / 2
        }

        x = min(max(x, bounds.minX + margin), bounds.maxX - bubbleSize.width - margin)
        y = min(max(y, bounds.minY + margin), bounds.maxY - bubbleSize.height - margin)

        chatPanel.setFrameOrigin(NSPoint(x: x, y: y))
    }

    // MARK: - 30fps Behavior Loop

    private func startBehaviorLoop() {
        lastTickDate = Date()
        tickTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.stepLoop()
            }
        }
    }

    private func stepLoop() {
        let now = Date()
        let dt = min(0.1, now.timeIntervalSince(lastTickDate))
        lastTickDate = now

        engine.screenBounds = currentScreenVisibleFrame()
        engine.tick(dt: dt)

        if isPetVisible {
            petWindow.setFrameOrigin(engine.position)
        }
    }

    private func currentScreenVisibleFrame() -> CGRect {
        petWindow?.screen?.visibleFrame
            ?? NSScreen.main?.visibleFrame
            ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
    }

    // MARK: - Menu Bar & Right-Click Menu

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            if let icon = SpriteStore.shared.appIcon {
                let small = NSImage(size: NSSize(width: 18, height: 18))
                small.lockFocus()
                NSGraphicsContext.current?.imageInterpolation = .none
                icon.draw(in: NSRect(x: 0, y: 0, width: 18, height: 18))
                small.unlockFocus()
                button.image = small
            } else {
                button.title = "🕷️"
            }
            button.toolTip = "Spidey-Pet (Local Llama 3.2)"
        }
        statusItem.menu = buildContextMenu()
    }

    private func buildContextMenu() -> NSMenu {
        let menu = NSMenu()

        let chatItem = NSMenuItem(title: "Chat with Spidey", action: #selector(menuOpenChat), keyEquivalent: "")
        chatItem.target = self
        menu.addItem(chatItem)

        let showHideTitle = isPetVisible ? "Hide Spidey" : "Show Spidey"
        let showHideItem = NSMenuItem(title: showHideTitle, action: #selector(menuToggleVisible), keyEquivalent: "")
        showHideItem.target = self
        menu.addItem(showHideItem)

        menu.addItem(.separator())

        let pauseTitle = engine.isPaused ? "Resume Roaming" : "Stay Put (Pause Roaming)"
        let pauseItem = NSMenuItem(title: pauseTitle, action: #selector(menuTogglePause), keyEquivalent: "")
        pauseItem.target = self
        menu.addItem(pauseItem)

        let napTitle = (engine.state == .nap) ? "Wake Spidey Up" : "Sleep Until Disturbed"
        let napItem = NSMenuItem(title: napTitle, action: #selector(menuToggleNap), keyEquivalent: "")
        napItem.target = self
        menu.addItem(napItem)

        let musicTitle = musicPlayer.isEnabled ? "Thinking Music: ON (Click to Mute)" : "Thinking Music: OFF (Click to Enable)"
        let musicItem = NSMenuItem(title: musicTitle, action: #selector(menuToggleMusic), keyEquivalent: "")
        musicItem.target = self
        menu.addItem(musicItem)

        menu.addItem(.separator())

        let profileItem = NSMenuItem(title: "Open profile.md", action: #selector(menuOpenProfile), keyEquivalent: "")
        profileItem.target = self
        menu.addItem(profileItem)

        let notesItem = NSMenuItem(title: "Open Personal Notes Folder", action: #selector(menuOpenNotes), keyEquivalent: "")
        notesItem.target = self
        menu.addItem(notesItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Spidey", action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        return menu
    }

    @objc private func menuOpenChat() {
        if !isPetVisible { menuToggleVisible() }
        showChatPanel()
    }

    @objc private func menuToggleVisible() {
        isPetVisible.toggle()
        if isPetVisible {
            petWindow.orderFrontRegardless()
        } else {
            hideChatPanel()
            petWindow.orderOut(nil)
        }
        statusItem.menu = buildContextMenu()
    }

    @objc private func menuTogglePause() {
        engine.togglePause()
        statusItem.menu = buildContextMenu()
    }

    @objc private func menuToggleNap() {
        if engine.state == .nap {
            engine.wakeUp()
        } else {
            hideChatPanel()
            engine.napNow()
        }
        statusItem.menu = buildContextMenu()
    }

    @objc private func menuToggleMusic() {
        musicPlayer.toggleEnabled()
        statusItem.menu = buildContextMenu()
    }

    @objc private func menuOpenProfile() {
        openProfileFile()
    }

    @objc private func menuOpenNotes() {
        NSWorkspace.shared.open(ProjectPaths.notesDir())
    }

    @objc private func menuQuit() {
        NSApp.terminate(nil)
    }

    private func openProfileFile() {
        NSWorkspace.shared.open(ProjectPaths.profileURL())
    }
}
