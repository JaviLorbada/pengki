import AppKit
import SwiftUI

/// A view in a window of its own, used with the mouse: clicks at a point, and
/// where the view follows the pointer.
@MainActor
struct MouseWindow {
    private let window: NSWindow
    private let host: NSView

    init(_ view: some View, width: CGFloat, height: CGFloat) {
        let host = NSHostingView(rootView: view)
        self.host = host
        host.frame = CGRect(x: 0, y: 0, width: width, height: height)
        self.window = NSWindow(contentRect: host.frame, styleMask: [.titled], backing: .buffered, defer: false)
        self.window.isReleasedWhenClosed = false
        self.window.contentView = host
        self.window.orderFront(nil)
        // A click in a window without the keyboard would only bring it forward.
        self.window.becomeKey()
        host.layoutSubtreeIfNeeded()
    }

    /// The parts of the view that hear of the pointer moving, no button pressed.
    var followedAreas: [NSTrackingArea] {
        self.host.layoutSubtreeIfNeeded()
        return self.areas(in: self.host).filter { $0.options.contains(.mouseMoved) }
    }

    private func areas(in view: NSView) -> [NSTrackingArea] {
        view.trackingAreas + view.subviews.flatMap { self.areas(in: $0) }
    }

    /// Clicks at `point`, from the view's top-left corner.
    func click(_ point: CGPoint) {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            guard let event = NSEvent.mouseEvent(
                with: type,
                location: CGPoint(x: point.x, y: self.host.frame.height - point.y),
                modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: self.window.windowNumber,
                context: nil,
                eventNumber: 0,
                clickCount: 1,
                pressure: type == .leftMouseDown ? 1 : 0,
            )
            else {
                continue
            }

            self.window.sendEvent(event)
        }
    }

    func close() {
        self.window.close()
    }
}
