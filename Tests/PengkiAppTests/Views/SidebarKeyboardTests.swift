import AppKit
import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The sidebar by keyboard and for VoiceOver: every row a stop, the caches
/// as much as the screens.
@MainActor
@Suite("Sidebar keyboard")
struct SidebarKeyboardTests {
    private let fake = FakeApp()

    /// The sidebar's screens from the top, with no coding agents found.
    private let screens: [Screen] = [.overview, .cleaned] + Family.allCases.map(Screen.cache) + [
        .biggestThings, .xcodeVersions, .simulatorRuntimes, .simulators, .androidStudios, .androidSDK, .gradleCaches,
        .worktrees,
    ]

    @Test
    func `Down goes through every screen, the caches between Cleaned and the rest, and Up comes back`() async {
        let app = self.fake.app()
        app.showResults(sampleResults)
        let keyboard = KeyboardWindow(SidebarView().environment(models: app), width: 260, height: 900)
        defer { keyboard.close() }

        keyboard.tab()
        var visited = [app.window.screen]
        for _ in 0..<30 where app.window.screen != .worktrees {
            let before = app.window.screen
            keyboard.press(.down)
            // A group's own row takes the arrow and shows no screen.
            await Task.yield()
            if app.window.screen != before {
                visited.append(app.window.screen)
            }
        }
        #expect(visited == self.screens)
        while app.window.screen != .cache(.otherTools), visited.count < 60 {
            keyboard.press(.up)
            await Task.yield()
            visited.append(app.window.screen)
        }
        #expect(app.window.screen == .cache(.otherTools))
    }

    @Test
    func `VoiceOver reads each cache in one go with its size, on a row of its own, the one on show selected`() throws {
        #expect(AssistiveClient().isListening)
        let app = self.fake.app()
        app.showResults(sampleResults)
        app.window.show(.cache(.homebrew))
        let keyboard = KeyboardWindow(SidebarView().environment(models: app), width: 260, height: 900)
        defer { keyboard.close() }

        let outline = try #require(keyboard.window.contentView.flatMap(self.outline))
        let rows = try (0..<outline.numberOfRows).map { row in
            let view = try #require(outline.rowView(atRow: row, makeIfNecessary: true))
            return (said: AccessibilityElement(view).all.map(\.value), isSelected: outline.isRowSelected(row))
        }
        let caches = Family.allCases.map { "\($0.name), \(SizeText.of(kilobytes: app.scan.tally.kilobytes(of: $0)))" }
        #expect(caches.allSatisfy { cache in rows.contains { $0.said.contains(cache) } })
        #expect(rows.filter(\.isSelected).map(\.said).joined().contains(caches[2]))
        #expect(rows.count(where: \.isSelected) == 1)
    }

    /// The outline a sidebar's list is.
    private func outline(in view: NSView) -> NSOutlineView? {
        view as? NSOutlineView ?? view.subviews.lazy.compactMap(self.outline).first
    }
}
