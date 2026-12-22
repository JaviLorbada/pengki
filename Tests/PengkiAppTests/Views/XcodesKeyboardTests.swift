import AppKit
import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The Xcode versions by keyboard, with Keyboard navigation off, as a Mac
/// comes: on their own screen the list is one Tab stop, and the arrows move
/// the selection in it.
@MainActor
@Suite(
    "Xcode versions keyboard",
    .enabled("Keyboard navigation is off, as a Mac comes") {
        await MainActor.run { !NSApplication.shared.isFullKeyboardAccessEnabled }
    },
)
struct XcodesKeyboardTests {
    @Test
    func `Down and Up move the selection through the Xcodes, in a focused group VoiceOver reads row by row`(
    ) async throws {
        #expect(AssistiveClient().isListening)
        let app = FakeApp().app(extras: sampleExtras)
        app.window.show(.xcodeVersions)
        let keyboard = KeyboardWindow(XcodeVersionsView().environment(models: app), height: 600)
        defer { keyboard.close() }
        let xcodes = sampleExtras.xcodes

        keyboard.tab()
        let list = try #require(keyboard.tree.all.first { $0.role == "AXGroup" && $0.label == "Xcode versions" })
        #expect(list.isFocused)
        #expect(list.children.map(\.label) == xcodes.map { "\($0.title), \(SizeText.of(kilobytes: $0.kilobytes))" })

        keyboard.press(.down)
        await Condition { app.xcodes.current == xcodes[1] }.met()
        let moved = try #require(keyboard.tree.all.first { $0.role == "AXGroup" && $0.label == "Xcode versions" })
        #expect(moved.children.map(\.isSelected) == [false, true])
        // Its own button is still there, for VoiceOver to press.
        #expect(moved.children[1].all.contains { $0.role == "AXButton" && $0.label == "Reveal in Finder" })
        keyboard.press(.up)
        await Condition { app.xcodes.current == xcodes[0] }.met()
        #expect(app.xcodes.current == xcodes[0])
    }
}
