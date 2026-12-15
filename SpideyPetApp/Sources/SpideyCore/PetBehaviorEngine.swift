import CoreGraphics
import Foundation

public enum PetState: String, Sendable, Equatable {
    case idle
    case walkFloor
    case sit
    case nap
    case climbLeft
    case climbRight
    case hangCeiling
    case think
    case drag
    case paused

    /// Maps each behavior state to its pixel-art sprite sequence prefix.
    public var spriteAnimationName: String {
        switch self {
        case .idle: return "idle"
        case .walkFloor: return "walk"
        case .sit, .paused: return "sit"
        case .nap: return "nap"
        case .climbLeft, .climbRight: return "climb"
        case .hangCeiling: return "hang"
        case .think: return "think"
        case .drag: return "drag"
        }
    }

    public var frameCount: Int {
        switch self {
        case .idle, .sit, .paused, .hangCeiling, .drag: return 2
        case .nap, .think: return 3
        case .walkFloor, .climbLeft, .climbRight: return 4
        }
    }

    public var animationInterval: TimeInterval {
        switch self {
        case .walkFloor, .climbLeft, .climbRight: return 0.14
        case .think: return 0.16
        case .drag: return 0.18
        case .hangCeiling: return 0.45
        case .nap: return 0.65
        case .idle, .sit, .paused: return 0.85
        }
    }
}

/// Autonomous full-screen roaming & full-height wall-climbing state machine for Spidey.
/// Uses macOS screen coordinates where (0, 0) is bottom-left!
@MainActor
public final class PetBehaviorEngine: ObservableObject {
    @Published public private(set) var state: PetState = .idle
    @Published public private(set) var frameIndex: Int = 0
    @Published public private(set) var facingRight: Bool = true
    @Published public var position: CGPoint = .zero
    @Published public var isPaused: Bool = false
    @Published public private(set) var isChatOpen: Bool = false
    @Published public private(set) var isPointerHeld: Bool = false

    public let petSize: CGSize
    public var screenBounds: CGRect

    private var stateBeforeChatOrThink: PetState = .idle
    private var climbGoingUp: Bool = true
    private var hangMovingRight: Bool = true
    private var stateElapsed: TimeInterval = 0
    private var stateDuration: TimeInterval = 3.0
    private var frameElapsed: TimeInterval = 0

    // Movement speeds in points per second (scaled nicely for 2x 144x144 pet)
    private let walkSpeed: CGFloat = 90
    private let climbSpeed: CGFloat = 95
    private let hangSpeed: CGFloat = 62

    public init(
        petSize: CGSize = CGSize(width: 144, height: 144),
        screenBounds: CGRect = CGRect(x: 0, y: 0, width: 1440, height: 900)
    ) {
        self.petSize = petSize
        self.screenBounds = screenBounds
        // Spawn near bottom-right above Dock so Spidey is immediately visible
        let startX = max(screenBounds.minX + 40, screenBounds.maxX - petSize.width - 120)
        self.position = CGPoint(x: startX, y: screenBounds.minY)
        self.state = .walkFloor
        self.facingRight = false
        self.stateDuration = 5.0
    }

    /// Advance physics & sprite frame animation by `dt` seconds.
    public func tick(dt: TimeInterval) {
        // Always advance sprite animation frame so idle blink, nap Zzz, and Spidey-Sense stay alive
        frameElapsed += dt
        if frameElapsed >= state.animationInterval {
            frameElapsed = 0
            frameIndex = (frameIndex + 1) % max(1, state.frameCount)
        }

        // Never move while mouse is held down, dragging, chat is open, thinking, or user-paused!
        if isPointerHeld || state == .drag || state == .think || isChatOpen || isPaused {
            return
        }

        // Sleep peacefully UNTIL disturbed (click, drag, or menu Wake Up)!
        if state == .nap {
            position.y = screenBounds.minY
            return
        }

        stateElapsed += dt

        switch state {
        case .walkFloor:
            let dx = (facingRight ? 1 : -1) * walkSpeed * CGFloat(dt)
            position.x += dx
            position.y = screenBounds.minY

            if position.x <= screenBounds.minX {
                position.x = screenBounds.minX
                // Reached left screen edge: climb all the way up the left wall!
                if Double.random(in: 0...1) < 0.75 {
                    climbGoingUp = true
                    facingRight = false
                    enter(.climbLeft, duration: 999)
                } else {
                    facingRight = true
                }
            } else if position.x >= maxX {
                position.x = maxX
                // Reached right screen edge: climb all the way up the right wall!
                if Double.random(in: 0...1) < 0.75 {
                    climbGoingUp = true
                    facingRight = true
                    enter(.climbRight, duration: 999)
                } else {
                    facingRight = false
                }
            } else if stateElapsed >= stateDuration {
                pickNextFloorState()
            }

        case .climbLeft, .climbRight:
            // Climb the ENTIRE height of the screen without turning back halfway!
            position.x = (state == .climbLeft) ? screenBounds.minX : maxX
            facingRight = (state == .climbRight)
            let dy = (climbGoingUp ? 1 : -1) * climbSpeed * CGFloat(dt)
            position.y += dy

            if position.y >= maxY {
                position.y = maxY
                // Reached the full top of the screen: hang upside-down and patrol ceiling!
                hangMovingRight = (state == .climbLeft)
                enter(.hangCeiling, duration: Double.random(in: 6.0...10.0))
            } else if position.y <= screenBounds.minY {
                position.y = screenBounds.minY
                facingRight = (state == .climbLeft)
                enter(.walkFloor, duration: Double.random(in: 5.0...9.0))
            }

        case .hangCeiling:
            position.y = maxY
            let dx = (hangMovingRight ? 1 : -1) * hangSpeed * CGFloat(dt)
            position.x += dx

            if position.x <= screenBounds.minX {
                position.x = screenBounds.minX
                climbGoingUp = false
                enter(.climbLeft, duration: 999)
            } else if position.x >= maxX {
                position.x = maxX
                climbGoingUp = false
                enter(.climbRight, duration: 999)
            } else if stateElapsed >= stateDuration {
                hangMovingRight.toggle()
                stateElapsed = 0
                stateDuration = Double.random(in: 5.0...9.0)
            }

        case .idle, .sit:
            position.y = screenBounds.minY
            if stateElapsed >= stateDuration {
                facingRight = Bool.random()
                enter(.walkFloor, duration: Double.random(in: 5.0...9.5))
            }

        case .nap, .think, .drag, .paused:
            break
        }

        clampToScreen()
    }

    /// Immediately freeze movement on mouse-down so clicking Spidey NEVER moves him.
    public func setPointerHeld(_ held: Bool) {
        isPointerHeld = held
    }

    /// When clicked to open chat, make Spidey stand completely still in `.idle` (never run off!).
    public func setChatOpen(_ open: Bool) {
        isChatOpen = open
        if open {
            if state != .think {
                if state != .idle && state != .drag {
                    stateBeforeChatOrThink = state
                }
                enter(.idle, duration: 999)
            }
        } else if state != .think {
            if isPaused {
                enter(.paused, duration: 999)
            } else {
                resumeFromCurrentPosition()
            }
        }
    }

    public func setThinking(_ thinking: Bool) {
        if thinking {
            if state != .think {
                if !isChatOpen && state != .drag {
                    stateBeforeChatOrThink = state
                }
                enter(.think, duration: 999)
            }
        } else if state == .think {
            if isChatOpen {
                // Stay standing still while chat bubble remains open!
                enter(.idle, duration: 999)
            } else if isPaused {
                enter(.paused, duration: 999)
            } else {
                resumeFromCurrentPosition()
            }
        }
    }

    public func togglePause() {
        isPaused.toggle()
        if isPaused {
            enter(.paused, duration: 999)
        } else if !isChatOpen {
            resumeFromCurrentPosition()
        }
    }

    /// Put Spidey to sleep until explicitly disturbed!
    public func napNow() {
        isPaused = false
        isChatOpen = false
        position.y = screenBounds.minY
        enter(.nap, duration: .infinity)
    }

    /// Disturb / wake Spidey up from sleeping or pausing.
    public func wakeUp() {
        isPaused = false
        if state == .nap || state == .sit || state == .paused {
            if isChatOpen {
                enter(.idle, duration: 999)
            } else {
                position.y = screenBounds.minY
                facingRight = Bool.random()
                enter(.walkFloor, duration: 5.5)
            }
        }
    }

    public func beginDrag() {
        isPointerHeld = true
        enter(.drag, duration: 999)
    }

    public func updateDrag(to newOrigin: CGPoint) {
        position = newOrigin
        clampToScreen()
    }

    /// Release drag: snap cleanly to nearby ceiling or wall, or stand on the floor!
    public func endDrag() {
        isPointerHeld = false
        let edgeSnap: CGFloat = 60
        if isChatOpen {
            enter(.idle, duration: 999)
            return
        }
        if isPaused {
            enter(.paused, duration: 999)
            return
        }
        if position.y >= maxY - edgeSnap {
            position.y = maxY
            enter(.hangCeiling, duration: Double.random(in: 5.0...9.0))
        } else if position.x <= screenBounds.minX + edgeSnap {
            position.x = screenBounds.minX
            climbGoingUp = true
            enter(.climbLeft, duration: 999)
        } else if position.x >= maxX - edgeSnap {
            position.x = maxX
            climbGoingUp = true
            enter(.climbRight, duration: 999)
        } else {
            position.y = screenBounds.minY
            enter(.idle, duration: 2.5)
        }
    }

    public func clampToScreen() {
        position.x = min(max(position.x, screenBounds.minX), maxX)
        position.y = min(max(position.y, screenBounds.minY), maxY)
    }

    private func resumeFromCurrentPosition() {
        if position.y >= maxY - 12 {
            position.y = maxY
            enter(.hangCeiling, duration: Double.random(in: 5.0...9.0))
        } else if position.x <= screenBounds.minX + 12 && position.y > screenBounds.minY + 16 {
            position.x = screenBounds.minX
            enter(.climbLeft, duration: 999)
        } else if position.x >= maxX - 12 && position.y > screenBounds.minY + 16 {
            position.x = maxX
            enter(.climbRight, duration: 999)
        } else {
            position.y = screenBounds.minY
            enter(.walkFloor, duration: Double.random(in: 5.0...9.0))
        }
    }

    private var maxX: CGFloat {
        max(screenBounds.minX, screenBounds.maxX - petSize.width)
    }

    private var maxY: CGFloat {
        max(screenBounds.minY, screenBounds.maxY - petSize.height)
    }

    private func pickNextFloorState() {
        let roll = Double.random(in: 0...1)
        if roll < 0.30 {
            enter(.idle, duration: Double.random(in: 2.0...4.0))
        } else if roll < 0.55 {
            enter(.sit, duration: Double.random(in: 3.5...6.5))
        } else if roll < 0.78 {
            // Curl up and sleep until disturbed!
            enter(.nap, duration: .infinity)
        } else {
            facingRight.toggle()
            enter(.walkFloor, duration: Double.random(in: 5.0...8.5))
        }
    }

    private func enter(_ next: PetState, duration: TimeInterval) {
        state = next
        frameIndex = 0
        frameElapsed = 0
        stateElapsed = 0
        stateDuration = duration
    }
}
