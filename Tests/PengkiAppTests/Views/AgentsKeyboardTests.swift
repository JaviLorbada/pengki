import AppKit
import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// A coding agent's screen by keyboard, with Keyboard navigation off, as a
/// Mac comes: its parts are one Tab stop, and the arrows move the selection
/// in them.
@MainActor
@Suite(
    "Coding agents keyboard",
    .enabled("Keyboard navigation is off, as a Mac comes") {
        await MainActor.run { !NSApplication.shared.isFullKeyboardAccessEnabled }
    },
)
struct AgentsKeyboardTests {
    @Test
    func `Down and Up move the selection through what a tool keeps, in a focused group VoiceOver reads row by row`(
    ) async throws {
        #expect(AssistiveClient().isListening)
        let window = FakeNavigation()
        window.show(.agentTool("Atlas"))
        let listings = FakeListings()
        listings.agents = [AgentTool(name: "Atlas", parts: [
            AgentPart(kind: .history, paths: ["/h/.atlas/sessions"], kilobytes: 3_000_000),
            AgentPart(kind: .caches, paths: ["/h/.atlas/cache"], kilobytes: 200_000),
        ])]
        let agents = AgentsViewModel(window: window, scan: listings)
        let keyboard = KeyboardWindow(AgentToolView().environment(agents), height: 400)
        defer { keyboard.close() }

        keyboard.tab()
        let list = try #require(keyboard.tree.all.first { $0.role == "AXGroup" && $0.label == "What it keeps" })
        #expect(list.isFocused)
        #expect(list.children.map(\.isSelected) == [true, false])

        keyboard.press(.down)
        await Condition { agents.current?.kind == .caches }.met()
        let moved = try #require(keyboard.tree.all.first { $0.role == "AXGroup" && $0.label == "What it keeps" })
        #expect(moved.children.map(\.isSelected) == [false, true])
        keyboard.press(.up)
        await Condition { agents.current?.kind == .history }.met()
        #expect(agents.current?.kind == .history)
    }
}
