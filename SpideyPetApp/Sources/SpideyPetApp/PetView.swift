import AppKit
import SpideyCore
import SwiftUI

/// Renders the crisp 2x (144x144) nearest-neighbor pixel-art Spider-Man sprite inside
/// the transparent floating pet window.
struct PetSpriteView: View {
    @ObservedObject var engine: PetBehaviorEngine
    @ObservedObject var musicPlayer: ThinkingMusicPlayer

    var body: some View {
        ZStack(alignment: .topTrailing) {
            if let nsImage = SpriteStore.shared.frame(
                animation: engine.state.spriteAnimationName,
                index: engine.frameIndex
            ) {
                Image(nsImage: nsImage)
                    .interpolation(.none) // Razor-sharp retro pixel art at 6x integer scale!
                    .resizable()
                    .scaledToFit()
                    .frame(width: engine.petSize.width, height: engine.petSize.height)
                    .scaleEffect(x: shouldFlipHorizontally ? -1 : 1, y: 1)
            } else {
                Circle()
                    .fill(Color.red)
                    .frame(width: 96, height: 96)
                    .overlay(Text("🕷️").font(.largeTitle))
            }

            // Floating musical note badge while thinking music plays
            if engine.state == .think && musicPlayer.isPlaying {
                Text("🎵")
                    .font(.system(size: 22))
                    .offset(x: -6, y: 4)
                    .shadow(color: .black.opacity(0.65), radius: 3)
            }
        }
        .frame(width: engine.petSize.width, height: engine.petSize.height)
        .background(Color.clear)
    }

    private var shouldFlipHorizontally: Bool {
        switch engine.state {
        case .walkFloor, .climbLeft:
            return !engine.facingRight
        default:
            return false
        }
    }
}

/// Transparent AppKit mouse-interaction overlay on top of the pet window.
/// Freezes movement immediately on mouseDown and requires an intentional >9pt drag
/// so clicking Spidey NEVER accidentally jiggles or moves him!
final class PetInteractionOverlayView: NSView {
    var onPointerDown: (() -> Void)?
    var onPointerUpWithoutDrag: (() -> Void)?
    var onBeginDrag: (() -> Void)?
    var onDragTo: ((CGPoint) -> Void)?
    var onEndDrag: (() -> Void)?
    var contextMenuProvider: (() -> NSMenu)?

    private var mouseDownScreenPoint: NSPoint = .zero
    private var initialWindowOrigin: NSPoint = .zero
    private var isDragging = false

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {
        guard let win = window else { return }
        mouseDownScreenPoint = NSEvent.mouseLocation
        initialWindowOrigin = win.frame.origin
        isDragging = false
        onPointerDown?()
    }

    override func mouseDragged(with event: NSEvent) {
        let current = NSEvent.mouseLocation
        let dx = current.x - mouseDownScreenPoint.x
        let dy = current.y - mouseDownScreenPoint.y

        // Require deliberate drag distance (>9pt) so clicks never move Spidey
        if !isDragging && hypot(dx, dy) > 9 {
            isDragging = true
            onBeginDrag?()
        }

        if isDragging {
            let newOrigin = CGPoint(
                x: initialWindowOrigin.x + dx,
                y: initialWindowOrigin.y + dy
            )
            onDragTo?(newOrigin)
        }
    }

    override func mouseUp(with event: NSEvent) {
        if isDragging {
            isDragging = false
            onEndDrag?()
        } else {
            onPointerUpWithoutDrag?()
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        if let menu = contextMenuProvider?() {
            NSMenu.popUpContextMenu(menu, with: event, for: self)
        }
    }
}
