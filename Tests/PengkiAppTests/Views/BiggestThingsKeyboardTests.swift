import AppKit
import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The biggest things by keyboard, with Keyboard navigation off, as a Mac
/// comes: the arrows move the selection, and only the inspector's button
/// leaves the list.
@MainActor
@Suite(
    "Biggest things keyboard",
    .enabled("Keyboard navigation is off, as a Mac comes") {
        await MainActor.run { !NSApplication.shared.isFullKeyboardAccessEnabled }
    },
)
struct BiggestThingsKeyboardTests {
    @Test
    func `the arrows, Space and Select, which a click does too, stay in the list`() async throws {
        #expect(AssistiveClient().isListening)
        let app = FakeApp().app(extras: Extras(simulators: sampleSimulators))
        app.window.show(.biggestThings)
        let keyboard = KeyboardWindow(BiggestThingsView().environment(models: app), height: 600)
        defer { keyboard.close() }
        let things = app.biggestThings.things

        keyboard.tab()
        let list = try #require(keyboard.tree.all.first { $0.role == "AXGroup" && $0.label == "Biggest things" })
        #expect(list.isFocused)
        #expect(list.children.map(\.label) == things.map(\.accessibilityLabel))

        keyboard.press(.down)
        await Condition { app.biggestThings.current == things[1] }.met()
        keyboard.press(.space)
        try #require(self.row(things[3], in: keyboard)).perform("Select")
        await Condition { app.biggestThings.current == things[3] }.met()
        keyboard.press(.up)
        await Condition { app.biggestThings.current == things[2] }.met()
        try #require(self.row(things[0], in: keyboard)).perform("Select")
        await Condition { app.biggestThings.current == things[0] }.met()
        #expect(try #require(self.row(things[0], in: keyboard)).isSelected)
        #expect(app.window.screen == .biggestThings)
    }

    @Test
    func `the inspector shows the one selected, and its button opens it on its own screen`() async throws {
        #expect(AssistiveClient().isListening)
        let app = FakeApp().app(extras: Extras(simulators: sampleSimulators))
        app.window.show(.biggestThings)
        let thing = app.biggestThings.things[1]
        let inspector = KeyboardWindow(BigThingInspectorView().environment(models: app), height: 600)
        defer { inspector.close() }

        app.biggestThings.select(thing)
        await Condition { inspector.tree.all.contains { $0.value == thing.name || $0.label == thing.name } }.met()
        let button = try #require(inspector.tree.all.first { $0.label == "Show in Simulators" })
        #expect(app.window.screen == .biggestThings)
        button.press()
        await Condition { app.window.screen == .simulators }.met()
        #expect(app.simulators.current?.name == thing.name)
    }

    private func row(_ thing: BigThing, in keyboard: KeyboardWindow) -> AccessibilityElement? {
        keyboard.tree.all.first { $0.label == thing.accessibilityLabel }
    }

    @Test
    func `coming back to the list shows the one opened, past the window's edge too`() async {
        #expect(AssistiveClient().isListening)
        let simulators = (0..<30).map { index in
            Simulator(named: "iPhone \(index)", kilobytes: Int64(9_000_000 - index), daysAgo: 60)
        }
        let app = FakeApp().app(extras: Extras(simulators: simulators))
        let opened = app.biggestThings.things[25]
        app.biggestThings.open(opened)
        app.window.show(.biggestThings)
        let keyboard = KeyboardWindow(BiggestThingsView().environment(models: app), height: 600)
        defer { keyboard.close() }

        // The scroll asked for as the list shows lands on its next pass.
        for _ in 0..<5 {
            _ = keyboard.tree
            await Task.yield()
        }
        let selected = keyboard.tree.all.filter(\.isSelected)
        #expect(selected.map(\.label) == [opened.accessibilityLabel])
        #expect(selected.allSatisfy { keyboard.window.frame.contains($0.frame) })
    }
}
