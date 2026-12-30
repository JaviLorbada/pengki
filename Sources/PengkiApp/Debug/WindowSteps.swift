#if DEBUG
import AppKit

/// What a person would do in the window, one step after another, for a debug
/// launch with `PENGKI_STEPS="click:Clean;key:down"`:
///
/// - `click:Label` clicks the middle of the one thing VoiceOver calls that,
///   or, when nothing is called exactly that, whose name starts so;
/// - `click:900,40` clicks that point, from the window's top-left corner;
/// - `key:down` types a key: an arrow, `space`, `return`, `escape`, `tab` or
///   a letter, with `cmd+`, `shift+` or `option+` before it if need be.
///
/// The clicks and keys are events sent to this app alone, which it handles as
/// it does the mouse's and the keyboard's. After each step it waits for a
/// clean or a scan the step started, and captures the window, with any
/// question over it, as `<capture>-1.png` and on. Before `key:cmd+q` it
/// doesn't wait, so that quits during the clean. At the end it says how many
/// windows Finder has gained.
@MainActor
struct WindowSteps {
    let steps: [Substring]
    let window: NSWindow
    let app: AppCoordinator
    /// `PENGKI_CAPTURE`, whose name each step's picture starts with.
    let capture: String

    /// Where a step lands: the window `PENGKI_PERFORM` opened, such as
    /// Settings, or the main one, and in it the question over it; first, a
    /// question that stands apart from both.
    private var front: NSWindow {
        if let question = NSApplication.shared.modalWindow {
            return question
        }

        let window = DebugLaunch.opened ?? self.window
        return window.attachedSheet ?? window
    }

    func run() async {
        // SwiftUI names its controls only for an assistive app, such as
        // VoiceOver, which says it is there by setting this.
        let setValue = NSSelectorFromString("accessibilitySetValue:forAttribute:")
        _ = unsafe NSApplication.shared.perform(setValue, with: true, with: "AXEnhancedUserInterface")
        let finderWindows = self.finderWindows
        // While the Mac is locked no window gets the keyboard, and lists
        // take neither clicks nor keys without it, so it is told it has.
        if DebugLaunch.drawsActive {
            self.front.becomeKey()
        }
        await DebugLaunch.waitForSteadyDrawing(of: self.window)
        for (index, step) in self.steps.enumerated() {
            let parts = step.split(separator: ":", maxSplits: 1).map(String.init)
            let done = switch (parts.first, parts.last) {
            case let ("click", target?):
                self.click(target)
            case let ("key", key?):
                self.press(key)
            default:
                "no such step"
            }
            DebugLaunch.trace("step \(index + 1), \(step): \(done)")
            await self.settle(beforeQuitting: self.steps.dropFirst(index + 1).first == "key:cmd+q")
            self.picture(index + 1)
        }
        // Finder opens its windows in its own time.
        try? await Task.sleep(for: .seconds(2))
        DebugLaunch.trace("Finder windows: \(finderWindows) before, \(self.finderWindows) after")
    }

    /// Waits for what the step started. What a button does starts a moment
    /// after the click, and nothing says that it is about to. The wait
    /// outlasts a double click, whose second click a button ignores: Put Back
    /// comes up where Clean was.
    private func settle(beforeQuitting: Bool) async {
        try? await Task.sleep(for: .seconds(NSEvent.doubleClickInterval + 0.2))
        await DebugLaunch.wait(atMost: .seconds(60)) {
            beforeQuitting || NSApplication.shared.modalWindow != nil
                || !self.app.scan.isCleaning && !self.app.scan.isScanning
        }
        // Under a question about quitting, the clean goes on drawing.
        if NSApplication.shared.modalWindow == nil {
            await DebugLaunch.waitForSteadyDrawing(of: self.window)
        }
        await DebugLaunch.waitForSteadyDrawing(of: self.front)
    }

    private func picture(_ number: Int) {
        let front = self.front
        let path = "\(self.capture.dropLast(".png".count))-\(number).png"
        guard let parent = front.sheetParent, let screen = NSScreen.screens.first else {
            DebugLaunch.trace(DebugLaunch.capture(front, to: path) ? "captured \(path)" : "capture failed")
            return
        }

        // A sheet with the window under it: that part of the screen, whose
        // corner is at the top.
        var area = parent.frame
        area.origin.y = screen.frame.height - area.maxY
        let drawn = DebugLaunch.capture(windowNumber: front.windowNumber, over: area, to: path)
        DebugLaunch.trace(drawn ? "captured \(path)" : "capture failed")
    }

    private func click(_ target: String) -> String {
        let front = self.front
        let numbers = target.split(separator: ",").compactMap { Double($0) }
        if numbers.count == 2 {
            return DebugLaunch.click(at: CGPoint(x: numbers[0], y: numbers[1]), in: front)
        }
        let controls = self.controls(in: front)
        let named = controls.filter { $0.name == target }
        let matches = named.isEmpty ? controls.filter { $0.name.hasPrefix(target) } : named
        guard let control = matches.first, matches.count == 1 else {
            let names = (matches.isEmpty ? controls : matches).map(\.name).joined(separator: " | ")
            return "\(matches.isEmpty ? "nothing is" : "\(matches.count) things are") called that: \(names)"
        }
        guard front.frame.contains(CGPoint(x: control.frame.midX, y: control.frame.midY)) else {
            return "\"\(control.name)\" is out of sight: SCROLL to it, or make the window taller"
        }

        let point = CGPoint(x: control.frame.midX - front.frame.minX, y: front.frame.maxY - control.frame.midY)
        return "\"\(control.name)\", \(DebugLaunch.click(at: point, in: front))"
    }

    /// Everything with a name in the window, as VoiceOver reads it, that isn't dimmed.
    private func controls(in window: NSWindow) -> [(name: String, frame: CGRect)] {
        var found: [(name: String, frame: CGRect)] = []
        var queue: [Any] = [window]
        while let element = queue.popLast() {
            let object = element as AnyObject
            let name = ["accessibilityLabel", "accessibilityTitle"]
                .lazy
                .compactMap { self.text(of: element, $0) }
                .first
            if let name, let frame = object.accessibilityFrame?(), !frame.isEmpty, !(element is NSWindow),
               object.isAccessibilityEnabled?() ?? true
            {
                found.append((name, frame))
            }
            queue += (object.accessibilityChildren?() ?? []).reversed()
        }
        return found
    }

    /// What the element answers to that, if it says anything. A menu button's
    /// title comes as styled text, whatever AppKit's Swift interface says.
    private func text(of element: Any, _ key: String) -> String? {
        guard let object = element as? NSObject, object.responds(to: NSSelectorFromString(key)) else {
            return nil
        }

        let value = object.value(forKey: key)
        let text = (value as? NSAttributedString)?.string ?? value as? String
        return text.flatMap { $0.isEmpty ? nil : $0 }
    }

    private func press(_ key: String) -> String {
        let parts = key.split(separator: "+").map(String.init)
        let keys: [String: (characters: String, code: UInt16)] = [
            "up": ("\u{F700}", 126), "down": ("\u{F701}", 125), "left": ("\u{F702}", 123), "right": ("\u{F703}", 124),
            "space": (" ", 49), "return": ("\r", 36), "escape": ("\u{1B}", 53), "tab": ("\t", 48),
        ]
        guard let name = parts.last, let key = keys[name] ?? (name.count == 1 ? (name, 0) : nil) else {
            return "no such key"
        }

        var flags: NSEvent.ModifierFlags = ["up", "down", "left", "right"].contains(name)
            ? [.numericPad, .function]
            : []
        for modifier in parts.dropLast() {
            flags.formUnion(["cmd": .command, "shift": .shift, "option": .option][modifier] ?? [])
        }
        let front = self.front
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            guard let event = NSEvent.keyEvent(
                with: type,
                location: .zero,
                modifierFlags: flags,
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: front.windowNumber,
                context: nil,
                characters: key.characters,
                charactersIgnoringModifiers: key.characters,
                isARepeat: false,
                keyCode: key.code,
            ) else {
                return "could not make a key press"
            }

            NSApplication.shared.sendEvent(event)
        }
        return "typed, with \(front.firstResponder.map { String(describing: type(of: $0)) } ?? "nothing") listening"
    }

    /// How many windows Finder has open, on any Space; the desktop isn't one.
    private var finderWindows: Int {
        let windows = CGWindowListCopyWindowInfo(.excludeDesktopElements, kCGNullWindowID) as? [[String: Any]] ?? []
        let finder = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first
        return windows.count { window in
            window[kCGWindowOwnerPID as String] as? pid_t == finder?.processIdentifier
                && window[kCGWindowLayer as String] as? Int == 0
        }
    }
}
#endif
