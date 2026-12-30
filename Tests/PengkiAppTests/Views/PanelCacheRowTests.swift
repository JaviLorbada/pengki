import AppKit
import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// What VoiceOver finds in the menu bar panel for the caches.
@MainActor
@Suite("Menu bar panel's rows")
struct PanelCacheRowTests {
    private let fake = FakeApp()

    private func panel() -> (AppCoordinator, AccessibilityTree) {
        let app = self.fake.app()
        app.showResults(sampleResults)
        return (app, AccessibilityTree(MenuBarPanelView().environment(models: app), width: 280, height: 480))
    }

    @Test
    func `each cache is a button with its name and size, and a press anywhere on its row opens it`() {
        let (app, tree) = self.panel()
        let sizes = app.menuBar.caches.rows.map { SizeText.of(kilobytes: $0.kilobytes ?? 0) }
        let names = ["Xcode", "Simulators without a runtime", "Swift packages", "Homebrew", "npm", "Other tools"]
        let labels = zip(names, sizes).map { "\($0), \($1)" }
        let rows = tree.all.filter { $0.role == "AXButton" && labels.contains($0.label) }
        #expect(rows.map(\.label) == labels)
        #expect(rows.allSatisfy { $0.frame.width == 264 }, "past the panel's text, to 8 off its edges")
        #expect(rows.map(\.frame.height) == [24, 37, 24, 24, 24, 24])
        rows[1].press()
        #expect(app.window.screen == .cache(.xcode))
        #expect(app.overview.selection == .simulators)
        #expect(app.window.openRequests == 1)
    }

    @Test
    func `a cache that was cleaned says so`() {
        let tree = AccessibilityTree(
            PanelCacheRowView(cache: PanelCache(entry: .cache(.npm), kilobytes: 0, state: .cleaned), open: {}),
            width: 264,
            height: 24,
        )
        #expect(tree.all.first { $0.role == "AXButton" }?.label == "npm, Cleaned")
    }
}
