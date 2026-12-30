import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// A list taller than its window, by keyboard, with Keyboard navigation off,
/// as a Mac comes: the selected row stays in view, whole.
@MainActor
@Suite(
    "The selected row in view",
    .enabled("Keyboard navigation is off, as a Mac comes") {
        await MainActor.run { !NSApplication.shared.isFullKeyboardAccessEnabled }
    },
)
struct SelectedRowInViewTests {
    /// Thirty, about twice what the window shows, every other one with a name
    /// that makes its row taller.
    private let listed = (0..<30).map { index in
        let copy = index.isMultiple(of: 2) ? String(repeating: " for the next checkout", count: 6) : ""
        return Simulator(named: "iPhone \(index)\(copy)", kilobytes: Int64(9_000_000 - index), daysAgo: 60)
    }

    /// Whether the selected row is `simulator`'s and all of it shows.
    private func shows(_ simulator: Simulator, in keyboard: KeyboardWindow) async -> Bool {
        // A scroll asked for as the list shows lands on its next pass.
        for _ in 0..<5 {
            _ = keyboard.tree
            await Task.yield()
        }
        let selected = keyboard.tree.all.filter(\.isSelected)
        return selected.count == 1
            && selected[0].label.hasPrefix("\(simulator.name),")
            && keyboard.window.frame.contains(selected[0].frame)
    }

    @Test
    func `the arrows keep the selected row in view, past the window's edge too`() async throws {
        #expect(AssistiveClient().isListening)
        let app = FakeApp().app(extras: Extras(simulators: self.listed))
        app.window.show(.simulators)
        app.simulators.select(self.listed[10])
        let keyboard = KeyboardWindow(SimulatorsView().environment(models: app), height: 600)
        defer { keyboard.close() }

        keyboard.tab()
        for simulator in self.listed[11...16] {
            keyboard.press(.down)
            await Condition { app.simulators.current == simulator }.met()
            // Stops here, rather than wait as long for each row after it.
            try #require(app.simulators.current == simulator)
            #expect(await self.shows(simulator, in: keyboard), "\(simulator.name)")
        }
    }

    @Test
    func `a list opens with the row chosen before in view`() async {
        #expect(AssistiveClient().isListening)
        let app = FakeApp().app(extras: Extras(simulators: self.listed))
        app.window.show(.simulators)
        app.simulators.select(self.listed[25])
        let keyboard = KeyboardWindow(SimulatorsView().environment(models: app), height: 600)
        defer { keyboard.close() }
        #expect(await self.shows(self.listed[25], in: keyboard))
    }
}
