import AppKit
import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The simulators by keyboard, with Keyboard navigation off, as a Mac comes:
/// both cards are one Tab stop, and the arrows move the selection from one
/// into the other.
@MainActor
@Suite(
    "Simulators keyboard",
    .enabled("Keyboard navigation is off, as a Mac comes") {
        await MainActor.run { !NSApplication.shared.isFullKeyboardAccessEnabled }
    },
)
struct SimulatorsKeyboardTests {
    @Test
    func `Down moves the selection from the simulators into the previews and tests ones, and VoiceOver reads each`(
    ) async throws {
        #expect(AssistiveClient().isListening)
        let app = FakeApp().app(extras: sampleExtras)
        app.window.show(.simulators)
        let keyboard = KeyboardWindow(SimulatorsView().environment(models: app), height: 800)
        defer { keyboard.close() }
        let simulators = app.simulators
        let listed = simulators.simulators + simulators.previewsAndTests
        let labels = listed.map { $0.accessibilityLabel(staleDays: simulators.staleDays) }

        keyboard.tab()
        let list = try #require(keyboard.tree.all.first { $0.role == "AXGroup" && $0.label == "Simulators" })
        #expect(list.isFocused)
        #expect(list.all.map(\.label).filter(labels.contains) == labels)

        // From the flagged one, shown before any is chosen, past the last
        // simulator to the first Xcode made on its own.
        for _ in 0..<4 {
            keyboard.press(.down)
        }
        await Condition { simulators.current == listed[5] }.met()
        let moved = try #require(keyboard.tree.all.first { $0.role == "AXGroup" && $0.label == "Simulators" })
        #expect(moved.all.filter(\.isSelected).map(\.label) == [labels[5]])
    }
}
