import SwiftUI

/// A view in a window that is never shown, and what it draws there at any
/// moment, in the middle of an animation too.
@MainActor
struct DrawnView {
    private let window: NSWindow
    private let host: NSView

    init(_ view: some View, width: CGFloat, height: CGFloat) {
        self.host = NSHostingView(rootView: view.frame(width: width, height: height))
        self.window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: width, height: height),
            styleMask: [.titled],
            backing: .buffered,
            defer: false,
        )
        self.window.isReleasedWhenClosed = false
        self.window.contentView = self.host
        self.host.layoutSubtreeIfNeeded()
    }

    /// Takes the view out of the window, as when the menu bar panel closes.
    func close() {
        self.window.contentView = nil
    }

    /// Puts it back, as when the panel opens again.
    func open() {
        self.window.contentView = self.host
    }

    /// What it draws now, with every change made so far.
    func picture() -> Data {
        CATransaction.flush()
        self.host.layoutSubtreeIfNeeded()
        guard let image = self.host.bitmapImageRepForCachingDisplay(in: self.host.bounds) else {
            return Data()
        }

        self.host.cacheDisplay(in: self.host.bounds, to: image)
        return image.tiffRepresentation ?? Data()
    }
}
