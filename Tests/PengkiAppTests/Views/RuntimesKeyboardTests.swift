import AppKit
import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The simulator runtimes by keyboard, with Keyboard navigation off, as a
/// Mac comes: the runtimes are one Tab stop, and the arrows move the
/// selection in them.
@MainActor
@Suite(
    "Simulator runtimes keyboard",
    .enabled("Keyboard navigation is off, as a Mac comes") {
        await MainActor.run { !NSApplication.shared.isFullKeyboardAccessEnabled }
    },
)
struct RuntimesKeyboardTests {
    @Test
    func `Down and Up move the selection through the runtimes, in a focused group VoiceOver reads row by row`(
    ) async throws {
        #expect(AssistiveClient().isListening)
        let app = FakeApp().app(extras: sampleExtras)
        app.window.show(.simulatorRuntimes)
        let keyboard = KeyboardWindow(SimulatorRuntimesView().environment(models: app), height: 700)
        defer { keyboard.close() }
        let runtimes = sampleExtras.runtimes

        keyboard.tab()
        let list = try #require(keyboard.tree.all.first { $0.role == "AXGroup" && $0.label == "Runtimes" })
        #expect(list.isFocused)
        #expect(list.children.count == runtimes.count)
        for (row, runtime) in zip(list.children, runtimes) {
            #expect(row.label.hasPrefix("\(runtime.title), "))
        }

        // From the flagged one, shown before any is chosen.
        keyboard.press(.down)
        await Condition { app.runtimes.current == runtimes[2] }.met()
        keyboard.press(.up)
        keyboard.press(.up)
        await Condition { app.runtimes.current == runtimes[0] }.met()
        let moved = try #require(keyboard.tree.all.first { $0.role == "AXGroup" && $0.label == "Runtimes" })
        #expect(moved.children.map(\.isSelected) == [true, false, false])
    }

    @Test
    func `the Xcodes below the runtimes, never selected on this screen, aren't a stop`() throws {
        #expect(AssistiveClient().isListening)
        let app = FakeApp().app(extras: sampleExtras)
        app.window.show(.simulatorRuntimes)
        let keyboard = KeyboardWindow(SimulatorRuntimesView().environment(models: app), height: 700)
        defer { keyboard.close() }

        keyboard.tab()
        keyboard.window.selectNextKeyView(nil)
        let xcodes = try #require(keyboard.tree.all.first { $0.role == "AXGroup" && $0.label == "Xcode versions" })
        #expect(!xcodes.isFocused)
        keyboard.press(.down)
        #expect(app.xcodes.selectedPath == nil)
    }
}
