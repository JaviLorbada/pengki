import AppKit
import SwiftUI
import Testing

/// A view in a window of its own, used by the keyboard as a person would:
/// Tab and Shift-Tab, and keys pressed where the focus is.
@MainActor
struct KeyboardWindow {
    /// A key pressed and let go, by its key code.
    enum Key: UInt16 {
        case returnKey = 36
        case space = 49
        case escape = 53
        case left = 123
        case right = 124
        case down = 125
        case up = 126

        /// What it types: a space, a return, an escape, or for an arrow AppKit's function key
        /// character, as `NSUpArrowFunctionKey` is.
        var characters: String {
            let arrows: [Self: String] = [.up: "\u{F700}", .down: "\u{F701}", .left: "\u{F702}", .right: "\u{F703}"]
            return switch self {
            case .returnKey:
                "\r"
            case .escape:
                "\u{1B}"
            default:
                arrows[self] ?? " "
            }
        }

        /// The arrows come from the numeric pad's function keys.
        var flags: NSEvent.ModifierFlags {
            [.returnKey, .space, .escape].contains(self) ? [] : [.numericPad, .function]
        }
    }

    let window: NSWindow
    private let host: NSView

    init(_ view: some View, width: CGFloat = 900, height: CGFloat = 1100) {
        let host = NSHostingView(rootView: view)
        self.host = host
        host.frame = CGRect(x: 0, y: 0, width: width, height: height)
        self.window = NSWindow(contentRect: host.frame, styleMask: [.titled], backing: .buffered, defer: false)
        self.window.isReleasedWhenClosed = false
        self.window.contentView = host
        self.window.orderFront(nil)
        host.layoutSubtreeIfNeeded()
        // As a click in the window does.
        self.window.makeFirstResponder(host)
    }

    /// What Tab does: AppKit moves focus to the next key view. Asked for
    /// directly, since a synthetic Tab event reaches SwiftUI only while it
    /// already has focus.
    func tab(sourceLocation: SourceLocation = #_sourceLocation) {
        let before = self.window.firstResponder
        self.window.selectNextKeyView(nil)
        #expect(self.window.firstResponder !== before, "focus moved", sourceLocation: sourceLocation)
    }

    /// What Shift-Tab does: AppKit moves focus to the previous key view.
    func shiftTab() {
        self.window.selectPreviousKeyView(nil)
    }

    func press(_ key: Key) {
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            guard let event = NSEvent.keyEvent(
                with: type,
                location: .zero,
                modifierFlags: key.flags,
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: self.window.windowNumber,
                context: nil,
                characters: key.characters,
                charactersIgnoringModifiers: key.characters,
                isARepeat: false,
                keyCode: key.rawValue,
            )
            else {
                continue
            }

            self.window.sendEvent(event)
        }
    }

    /// What VoiceOver finds in the window now, once an `AssistiveClient` is
    /// listening.
    var tree: AccessibilityElement {
        self.host.layoutSubtreeIfNeeded()
        return AccessibilityElement(self.host)
    }

    func close() {
        self.window.close()
    }
}
