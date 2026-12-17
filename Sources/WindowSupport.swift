import SwiftUI
import AppKit

/// A transparent AppKit view placed over a drag handle. It tracks the pointer
/// in screen coordinates and moves the host window itself, and accepts the
/// first click so the floating panel can be moved without activating the app.
struct WindowDragView: NSViewRepresentable {
    func makeNSView(context: Context) -> DragNSView {
        DragNSView()
    }

    func updateNSView(_ nsView: DragNSView, context: Context) {}

    final class DragNSView: NSView {
        private var startScreenPoint: NSPoint?
        private var startWindowOrigin: NSPoint?

        override var acceptsFirstResponder: Bool { false }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
            true
        }

        override func mouseDown(with event: NSEvent) {
            guard let window else { return }
            startScreenPoint = window.convertPoint(toScreen: event.locationInWindow)
            startWindowOrigin = window.frame.origin
        }

        override func mouseDragged(with event: NSEvent) {
            guard let window,
                  let startScreenPoint,
                  let startWindowOrigin else { return }
            let currentScreenPoint = window.convertPoint(toScreen: event.locationInWindow)
            window.setFrameOrigin(NSPoint(
                x: startWindowOrigin.x + currentScreenPoint.x - startScreenPoint.x,
                y: startWindowOrigin.y + currentScreenPoint.y - startScreenPoint.y
            ))
        }

        override func mouseUp(with event: NSEvent) {
            startScreenPoint = nil
            startWindowOrigin = nil
        }

        override func resetCursorRects() {
            addCursorRect(bounds, cursor: .openHand)
        }
    }
}

/// A corner grip that scales the floating panel from its top-left anchor.
/// It runs on AppKit's mouse-tracking path, so it works with window-directed
/// pointer events as well as a physical mouse.
struct WindowResizeHandleView: NSViewRepresentable {
    let coordinator: AppCoordinator

    func makeNSView(context: Context) -> ResizeNSView {
        let view = ResizeNSView()
        view.coordinator = coordinator
        view.toolTip = "拖动调整悬浮窗大小；双击恢复 100%"
        return view
    }

    func updateNSView(_ nsView: ResizeNSView, context: Context) {
        nsView.coordinator = coordinator
    }

    final class ResizeNSView: NSView {
        weak var coordinator: AppCoordinator?
        private var isDragging = false
        private var startScale: CGFloat = 1
        private var startScreenPoint: NSPoint = .zero

        override var acceptsFirstResponder: Bool { false }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
            true
        }

        override func mouseDown(with event: NSEvent) {
            guard let window, let coordinator else { return }
            if event.clickCount >= 2 {
                isDragging = false
                coordinator.setPanelScale(1.0, animated: true)
                return
            }
            isDragging = true
            startScale = coordinator.panelScale
            startScreenPoint = window.convertPoint(toScreen: event.locationInWindow)
        }

        override func mouseDragged(with event: NSEvent) {
            guard isDragging, let window, let coordinator else { return }
            let currentScreenPoint = window.convertPoint(toScreen: event.locationInWindow)
            let dx = currentScreenPoint.x - startScreenPoint.x
            let dy = currentScreenPoint.y - startScreenPoint.y
            let base = PanelMetrics.windowSize(
                expanded: coordinator.isPanelExpanded,
                scale: 1
            )
            // Dragging right increases width; dragging down (negative screen
            // delta) increases height. Average the two for a natural diagonal.
            let delta = (dx / base.width - dy / base.height) / 2
            coordinator.setPanelScale(startScale + delta)
        }

        override func mouseUp(with event: NSEvent) {
            isDragging = false
        }

        override func resetCursorRects() {
            addCursorRect(bounds, cursor: .openHand)
        }
    }
}

/// Borderless windows do not accept key status unless asked to.
final class KeyableWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// The always-on-top timer panel. It can become key for button clicks but
/// never steals the app's main-window role.
final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
