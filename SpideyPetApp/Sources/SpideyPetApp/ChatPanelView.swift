import AppKit
import SpideyCore
import SwiftUI

/// Native macOS translucent frosted-glass / cloud blur layer (`NSVisualEffectView`).
struct CloudyBlurBackdrop: NSViewRepresentable {
    let material: NSVisualEffectView.Material

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = .behindWindow
        view.state = .active
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.state = .active
    }
}

/// True organic puffy cloud silhouette built from overlapping soft cloud lobes
/// (zero hard rectangle corners!).
struct SpideyCloudShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height

        // Solid inner body connecting all outer puffs seamlessly
        let core = CGRect(
            x: rect.minX + w * 0.14,
            y: rect.minY + h * 0.14,
            width: w * 0.72,
            height: h * 0.72
        )
        path.addRoundedRect(in: core, cornerSize: CGSize(width: w * 0.16, height: h * 0.16))

        // Overlapping organic cloud puffs around the entire perimeter: (cx, cy, rx, ry)
        let puffs: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            // Top puffy dome
            (0.24, 0.16, 0.15, 0.12),
            (0.42, 0.11, 0.17, 0.11),
            (0.62, 0.12, 0.17, 0.11),
            (0.79, 0.17, 0.14, 0.12),
            // Right billowy edge
            (0.86, 0.34, 0.13, 0.15),
            (0.88, 0.54, 0.12, 0.16),
            (0.84, 0.74, 0.14, 0.15),
            // Bottom puffy base
            (0.73, 0.85, 0.16, 0.12),
            (0.52, 0.88, 0.19, 0.12),
            (0.30, 0.85, 0.16, 0.12),
            // Left billowy edge
            (0.16, 0.73, 0.14, 0.15),
            (0.12, 0.52, 0.12, 0.16),
            (0.15, 0.32, 0.14, 0.15),
        ]

        for (cx, cy, rx, ry) in puffs {
            let lobe = CGRect(
                x: rect.minX + (cx - rx) * w,
                y: rect.minY + (cy - ry) * h,
                width: rx * 2 * w,
                height: ry * 2 * h
            )
            path.addEllipse(in: lobe)
        }
        return path
    }
}

/// Animated red-and-blue Spider-Sense cloud mist & subtle comic lightning wisps
/// radiating around the organic puffy cloud perimeter.
struct SpideySenseCloudAura: View {
    let isThinking: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let angleDeg = (t * (isThinking ? 70.0 : 24.0)).truncatingRemainder(dividingBy: 360.0)
            let wave = (sin(t * (isThinking ? 5.2 : 2.3)) + 1.0) * 0.5

            ZStack {
                // Wide feathered red & blue Spidey-Sense mist bleeding softly into the desktop
                SpideyCloudShape()
                    .stroke(
                        AngularGradient(
                            colors: [
                                Color(red: 0.96, green: 0.12, blue: 0.22).opacity(isThinking ? 0.92 : 0.72),
                                Color(red: 0.12, green: 0.42, blue: 0.98).opacity(isThinking ? 0.92 : 0.72),
                                Color(red: 0.95, green: 0.16, blue: 0.26).opacity(isThinking ? 0.88 : 0.65),
                                Color(red: 0.18, green: 0.52, blue: 1.00).opacity(isThinking ? 0.90 : 0.70),
                                Color(red: 0.96, green: 0.12, blue: 0.22).opacity(isThinking ? 0.92 : 0.72),
                            ],
                            center: .center,
                            angle: .degrees(angleDeg)
                        ),
                        lineWidth: isThinking ? 22 : 16
                    )
                    .blur(radius: isThinking ? 24 : 20)
                    .padding(18)

                // Crisp pulsing Spider-Sense rim glow hugging the cloud puffs
                SpideyCloudShape()
                    .stroke(
                        LinearGradient(
                            colors: [
                                Color(red: 1.0, green: 0.22, blue: 0.30).opacity(0.35 + 0.45 * wave),
                                Color(red: 1.0, green: 0.84, blue: 0.26).opacity(isThinking ? (0.35 + 0.50 * wave) : (0.12 + 0.18 * wave)),
                                Color(red: 0.20, green: 0.56, blue: 1.0).opacity(0.38 + 0.45 * wave),
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: isThinking ? 6 : 3.5
                    )
                    .blur(radius: isThinking ? 9 : 7)
                    .padding(22)

                // Subtle comic Spidey-Sense lightning squiggles around outer cloud lobes
                Canvas { ctx, size in
                    let alpha: Double = (isThinking ? 0.55 : 0.28) + (isThinking ? 0.40 : 0.22) * wave
                    let wisps: [(CGPoint, CGFloat, Color)] = [
                        (CGPoint(x: 34, y: 74), -0.45, Color(red: 1.0, green: 0.25, blue: 0.32).opacity(alpha)),
                        (CGPoint(x: size.width - 34, y: 82), 0.45, Color(red: 0.30, green: 0.66, blue: 1.0).opacity(alpha)),
                        (CGPoint(x: 32, y: size.height - 86), 0.42, Color(red: 0.32, green: 0.68, blue: 1.0).opacity(alpha)),
                        (CGPoint(x: size.width - 36, y: size.height - 80), -0.42, Color(red: 1.0, green: 0.25, blue: 0.32).opacity(alpha)),
                        (CGPoint(x: size.width * 0.5, y: 20), 0.0, Color.yellow.opacity(isThinking ? alpha : alpha * 0.55)),
                    ]
                    for (pt, rot, color) in wisps {
                        var path = Path()
                        path.move(to: CGPoint(x: -11, y: -5))
                        path.addLine(to: CGPoint(x: -3, y: 3))
                        path.addLine(to: CGPoint(x: 4, y: -4))
                        path.addLine(to: CGPoint(x: 11, y: 5))

                        ctx.drawLayer { layer in
                            layer.translateBy(x: pt.x, y: pt.y)
                            layer.rotate(by: .radians(rot))
                            layer.stroke(
                                path,
                                with: .color(color),
                                style: StrokeStyle(lineWidth: isThinking ? 2.6 : 1.9, lineCap: .round, lineJoin: .round)
                            )
                        }
                    }
                }
                .blur(radius: isThinking ? 0.6 : 1.0)
            }
        }
        .allowsHitTesting(false)
    }
}

/// Puffy cloud-shaped red-and-blue Spider-Man chat window whose feathered mist edges
/// blend smoothly into the desktop background like Spidey-Sense!
struct ChatPanelView: View {
    @ObservedObject var viewModel: ChatViewModel
    @ObservedObject var musicPlayer: ThinkingMusicPlayer
    let onClose: () -> Void
    let onOpenProfile: () -> Void

    @FocusState private var inputFocused: Bool

    static let panelWidth: CGFloat = 472
    static let panelHeight: CGFloat = 532

    var body: some View {
        ZStack {
            // 1. Animated crimson-red & cobalt-blue Spidey-Sense cloud mist aura
            SpideySenseCloudAura(isThinking: viewModel.isStreaming)

            // 2. Puffy cloud-shaped translucent frosted backdrop colored in Spider-Man Red & Blue
            ZStack {
                CloudyBlurBackdrop(material: .hudWindow)

                // Rich red-to-blue Spider-Man atmospheric cloud gradient
                LinearGradient(
                    colors: [
                        Color(red: 0.78, green: 0.08, blue: 0.16).opacity(0.66), // Spider-Man crimson red
                        Color(red: 0.30, green: 0.10, blue: 0.38).opacity(0.58), // Rich red-blue blend center
                        Color(red: 0.07, green: 0.25, blue: 0.74).opacity(0.68), // Spider-Man cobalt blue
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                // Billowing red & blue cloud puffs inside the silhouette
                Circle()
                    .fill(Color(red: 0.96, green: 0.16, blue: 0.24).opacity(0.38))
                    .frame(width: 240, height: 240)
                    .blur(radius: 42)
                    .offset(x: -105, y: -135)
                Circle()
                    .fill(Color(red: 0.12, green: 0.44, blue: 0.98).opacity(0.42))
                    .frame(width: 250, height: 250)
                    .blur(radius: 46)
                    .offset(x: 105, y: 135)
                Circle()
                    .fill(Color(red: 0.16, green: 0.50, blue: 1.0).opacity(0.24))
                    .frame(width: 190, height: 190)
                    .blur(radius: 38)
                    .offset(x: 115, y: -115)
                Circle()
                    .fill(Color(red: 0.92, green: 0.14, blue: 0.22).opacity(0.25))
                    .frame(width: 190, height: 190)
                    .blur(radius: 38)
                    .offset(x: -110, y: 125)

                // Subtle dark readability veil in the center so chat text stays super legible
                RadialGradient(
                    colors: [
                        Color(red: 0.06, green: 0.07, blue: 0.15).opacity(0.42),
                        Color(red: 0.06, green: 0.07, blue: 0.15).opacity(0.18),
                        Color.clear,
                    ],
                    center: .center,
                    startRadius: 30,
                    endRadius: 215
                )
            }
            .padding(16)
            .mask(featheredCloudMask)

            // 3. Chat content nestled cleanly inside the safe interior of the cloud puffs
            VStack(spacing: 0) {
                headerBar
                if viewModel.includeLiveContext {
                    contextStrip
                }
                Divider().overlay(Color.white.opacity(0.16))
                messageList
                Divider().overlay(Color.white.opacity(0.16))
                inputBar
            }
            .frame(width: 326, height: 372)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .frame(width: Self.panelWidth, height: Self.panelHeight)
        .background(Color.clear)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                inputFocused = true
            }
        }
    }

    /// Feathered organic cloud mask so the scalloped puffs softly dissolve into the desktop!
    private var featheredCloudMask: some View {
        SpideyCloudShape()
            .fill(Color.white)
            .padding(10)
            .blur(radius: 10)
    }

    private var headerBar: some View {
        HStack(spacing: 8) {
            if let icon = SpriteStore.shared.appIcon {
                Image(nsImage: icon)
                    .interpolation(.none)
                    .resizable()
                    .frame(width: 24, height: 24)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text("Spidey")
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                HStack(spacing: 4) {
                    Circle()
                        .fill(viewModel.isStreaming ? Color.yellow : (viewModel.ollamaReady ? Color.green : Color.orange))
                        .frame(width: 6, height: 6)
                    Text(viewModel.statusLine)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.white.opacity(0.86))
                        .lineLimit(1)
                }
            }

            Spacer()

            // Thinking Music Toggle
            Button {
                musicPlayer.toggleEnabled()
            } label: {
                Image(systemName: musicPlayer.isEnabled ? "music.note" : "speaker.slash")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(musicPlayer.isEnabled ? Color.yellow : .white.opacity(0.55))
                    .frame(width: 26, height: 26)
                    .background(Color.white.opacity(0.15), in: Circle())
            }
            .buttonStyle(.plain)
            .help(musicPlayer.isEnabled ? "Thinking Music: ON" : "Thinking Music: Muted")

            // Live Read-Only Context Toggle
            Button {
                viewModel.includeLiveContext.toggle()
            } label: {
                Image(systemName: "brain.head.profile")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(viewModel.includeLiveContext ? Color.cyan : .white.opacity(0.55))
                    .frame(width: 26, height: 26)
                    .background(Color.white.opacity(0.15), in: Circle())
            }
            .buttonStyle(.plain)
            .help(viewModel.includeLiveContext ? "Live Mac & Notes Context: ON (Read-Only)" : "Live Context: OFF")

            // Clear History
            Button {
                viewModel.clearChat()
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(width: 26, height: 26)
                    .background(Color.white.opacity(0.15), in: Circle())
            }
            .buttonStyle(.plain)
            .help("Clear Chat")

            // Close Cloud
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(Color.white.opacity(0.18), in: Circle())
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.escape, modifiers: [])
            .help("Close (Esc)")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
    }

    private var contextStrip: some View {
        HStack(spacing: 5) {
            Image(systemName: "lock.shield")
                .font(.system(size: 9.5))
                .foregroundStyle(.cyan)
            if let snap = viewModel.lastSnapshot {
                Text("\(snap.activeApp) · \(snap.batterySummary) · \(snap.matchedNotes.count) note(s)")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.84))
                    .lineLimit(1)
            } else {
                Text("Read-only local context: profile + notes + Mac")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.80))
                    .lineLimit(1)
            }
            Spacer()
            Button("Edit") {
                onOpenProfile()
            }
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.yellow)
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
    }

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 9) {
                    ForEach(viewModel.messages) { msg in
                        messageBubble(msg)
                            .id(msg.id)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 10)
            }
            .onChange(of: viewModel.messages.last?.content) { _, _ in
                if let lastId = viewModel.messages.last?.id {
                    withAnimation(.easeOut(duration: 0.15)) {
                        proxy.scrollTo(lastId, anchor: .bottom)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func messageBubble(_ msg: ChatMessage) -> some View {
        let isUser = msg.role == "user"
        HStack {
            if isUser { Spacer(minLength: 28) }
            VStack(alignment: .leading, spacing: 4) {
                if msg.content.isEmpty && !isUser && viewModel.isStreaming {
                    HStack(spacing: 6) {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.75)
                        Text("Spidey-Sense tingling...")
                            .font(.system(size: 12, design: .rounded))
                            .foregroundStyle(.yellow)
                    }
                } else {
                    Text(msg.content)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.white)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(
                        isUser
                            ? Color(red: 0.88, green: 0.14, blue: 0.22).opacity(0.86) // Bold Spidey Red
                            : Color(red: 0.08, green: 0.28, blue: 0.72).opacity(0.72) // Rich Spidey Blue
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.8)
            )
            if !isUser { Spacer(minLength: 24) }
        }
    }

    private var inputBar: some View {
        HStack(spacing: 8) {
            TextField("Ask Spidey anything...", text: $viewModel.draftText)
                .textFieldStyle(.plain)
                .font(.system(size: 12.5))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(Color(red: 0.06, green: 0.12, blue: 0.30).opacity(0.68))
                )
                .overlay(
                    Capsule()
                        .strokeBorder(Color.white.opacity(0.24), lineWidth: 1)
                )
                .focused($inputFocused)
                .onSubmit {
                    viewModel.sendCurrentDraft()
                }
                .disabled(viewModel.isStreaming)

            if viewModel.isStreaming {
                Button {
                    viewModel.cancelGeneration()
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(Color.orange, in: Circle())
                }
                .buttonStyle(.plain)
                .help("Stop generating")
            } else {
                Button {
                    viewModel.sendCurrentDraft()
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(
                            viewModel.draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                ? Color.white.opacity(0.20)
                                : Color(red: 0.94, green: 0.14, blue: 0.22),
                            in: Circle()
                        )
                }
                .buttonStyle(.plain)
                .disabled(viewModel.draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .help("Send (Return)")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
    }
}
