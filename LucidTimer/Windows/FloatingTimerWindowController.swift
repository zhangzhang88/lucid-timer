import AppKit
import SwiftUI

private final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    var isCenterControlClickable: (() -> Bool)?

    private var dragStartScreenPoint: NSPoint?
    private var dragStartFrameOrigin: NSPoint?
    private var isDraggingPanel = false

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            let point = event.locationInWindow

            // Keep the two bottom control hit areas native-clickable.
            // All other points on the 200×200 timer surface initiate dragging.
            if isInsideControlArea(point) {
                isDraggingPanel = false
                super.sendEvent(event)
            } else {
                isDraggingPanel = true
                dragStartScreenPoint = convertPoint(toScreen: point)
                dragStartFrameOrigin = frame.origin
            }

        case .leftMouseDragged:
            guard isDraggingPanel,
                  let startPoint = dragStartScreenPoint,
                  let startOrigin = dragStartFrameOrigin else {
                super.sendEvent(event)
                return
            }

            let currentPoint = convertPoint(toScreen: event.locationInWindow)
            let deltaX = currentPoint.x - startPoint.x
            let deltaY = currentPoint.y - startPoint.y
            setFrameOrigin(NSPoint(
                x: startOrigin.x + deltaX,
                y: startOrigin.y + deltaY
            ))

        case .leftMouseUp:
            if isDraggingPanel {
                isDraggingPanel = false
                dragStartScreenPoint = nil
                dragStartFrameOrigin = nil
            } else {
                super.sendEvent(event)
            }

        default:
            super.sendEvent(event)
        }
    }

    private func isInsideControlArea(_ point: NSPoint) -> Bool {
        // SwiftUI controls are 36×36, inset 14 points from the bottom and sides.
        // Add a small hit slop to make them easy to click.
        let pauseArea = NSRect(x: 7, y: 7, width: 52, height: 52)
        let closeArea = NSRect(x: 141, y: 7, width: 52, height: 52)
        if pauseArea.contains(point) || closeArea.contains(point) {
            return true
        }
        if isCenterControlClickable?() == true {
            let resetArea = NSRect(x: 76, y: 7, width: 48, height: 48)
            return resetArea.contains(point)
        }
        return false
    }
}

@MainActor
public final class FloatingTimerWindowController: NSWindowController {
    public let timerID: UUID

    public init(manager: TimerManager, timerID: UUID, cascadeIndex: Int = 0) {
        self.timerID = timerID

        let windowSize = NSSize(width: 200, height: 200)
        let origin = Self.initialOrigin(for: windowSize, cascadeIndex: cascadeIndex)
        let contentRect = NSRect(origin: origin, size: windowSize)

        let panel = FloatingPanel(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.hidesOnDeactivate = false
        panel.isCenterControlClickable = { [weak manager] in
            guard let manager, let item = manager.timer(for: timerID) else { return false }
            return item.isStopwatch && item.isPaused && item.elapsed(at: manager.now) > 0
        }

        let glassView = FrostedGlassView(
            material: .hudWindow,
            blendingMode: .behindWindow,
            state: .active,
            // Softer neutral charcoal tint: let more wallpaper color pass
            // through while preserving the frosted-glass blur.
            tintColor: NSColor(srgbRed: 0.12, green: 0.12, blue: 0.13, alpha: 0.25),
            cornerRadius: 28
        )
        glassView.frame = NSRect(origin: .zero, size: windowSize)

        let hostingView = NSHostingView(
            rootView: FloatingTimerView(manager: manager, timerID: timerID)
        )
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor

        glassView.addSubview(hostingView)
        NSLayoutConstraint.activate([
            hostingView.leadingAnchor.constraint(equalTo: glassView.leadingAnchor),
            hostingView.trailingAnchor.constraint(equalTo: glassView.trailingAnchor),
            hostingView.topAnchor.constraint(equalTo: glassView.topAnchor),
            hostingView.bottomAnchor.constraint(equalTo: glassView.bottomAnchor)
        ])

        panel.contentView = glassView
        super.init(window: panel)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private static func initialOrigin(for size: NSSize, cascadeIndex: Int) -> NSPoint {
        let visibleFrame = NSScreen.main?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1280, height: 800)

        let step = CGFloat(cascadeIndex % 6) * 28
        let x = visibleFrame.maxX - size.width - 48 - step
        let y = visibleFrame.maxY - size.height - 48 - step
        return NSPoint(
            x: max(visibleFrame.minX + 20, x),
            y: max(visibleFrame.minY + 20, y)
        )
    }
}