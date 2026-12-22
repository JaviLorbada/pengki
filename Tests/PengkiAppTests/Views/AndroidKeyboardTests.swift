import AppKit
import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The Android screens by keyboard, with Keyboard navigation off, as a Mac
/// comes: a screen's cards are one Tab stop, and the arrows move the
/// selection from one card into the next.
@MainActor
@Suite(
    "Android keyboard",
    .enabled("Keyboard navigation is off, as a Mac comes") {
        await MainActor.run { !NSApplication.shared.isFullKeyboardAccessEnabled }
    },
)
struct AndroidKeyboardTests {
    @Test
    func `Down and Up move the selection through the SDK's cards, in a focused group VoiceOver reads row by row`(
    ) async throws {
        #expect(AssistiveClient().isListening)
        let app = FakeApp().app()
        app.scan.showListings(extras: nil, android: sampleAndroid)
        app.window.show(.androidSDK)
        let keyboard = KeyboardWindow(AndroidSDKView().environment(models: app), height: 800)
        defer { keyboard.close() }
        let entries = app.android.entries

        keyboard.tab()
        let list = try #require(keyboard.tree.all.first { $0.role == "AXGroup" && $0.label == "SDK and emulators" })
        #expect(list.isFocused)
        #expect(entries.allSatisfy { entry in list.all.contains { $0.label.hasPrefix("\(entry.title), ") } })

        for _ in entries {
            keyboard.press(.up)
        }
        await Condition { app.android.current == entries.first }.met()
        for _ in entries {
            keyboard.press(.down)
        }
        await Condition { app.android.current == entries.last }.met()
        let moved = try #require(keyboard.tree.all.first { $0.role == "AXGroup" && $0.label == "SDK and emulators" })
        let last = try #require(entries.last)
        #expect(moved.all.filter(\.isSelected).map(\.label).allSatisfy { $0.hasPrefix("\(last.title), ") })
        #expect(moved.all.filter(\.isSelected).count == 1)
    }
}
