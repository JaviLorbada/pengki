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

    private func boxes(in tree: AccessibilityTree) -> [AccessibilityElement] {
        tree.all.filter { $0.role == "AXCheckBox" }
    }

    @Test
    func `each cache is a checkbox with its name and size, and what can't come back a button`() throws {
        let (app, tree) = self.panel()
        let size = { (entry: PanelEntry) in
            SizeText.of(kilobytes: app.scan.tally.kilobytes(of: entry.items))
        }
        let ticked: [Family] = [.xcode, .swiftPackages, .npm, .otherTools]
        #expect(self.boxes(in: tree).map(\.label) == ticked.map { "\($0.name), \(size(.cache($0)))" })
        #expect(self.boxes(in: tree).map(\.value) == ["1", "1", "0", "1"])
        let buttons = tree.all.filter { $0.role == "AXButton" && $0.label.contains("Open…") }
        #expect(buttons.map(\.label) == [
            "Simulators without a runtime, Open…, \(size(.apart(.simulators)))",
            "Homebrew, Open…, \(size(.cache(.homebrew)))",
        ])
        try #require(buttons.first).press()
        #expect(app.window.screen == .cache(.xcode))
        #expect(app.overview.selection == .simulators)
        #expect(app.window.openRequests == 1)
    }

    @Test
    func `a press anywhere on a row ticks it, and the total follows`() throws {
        let (app, tree) = self.panel()
        let rows = tree.all.filter { ["AXCheckBox", "AXButton"].contains($0.role) }.prefix(6)
        #expect(rows.allSatisfy { $0.frame.width == 264 }, "past the panel's text, to 8 off its edges")
        #expect(rows.map(\.frame.height) == [24, 37, 24, 24, 24, 24])
        let before = app.menuBar.caches.kilobytes
        try #require(self.boxes(in: tree).first { $0.label.hasPrefix("npm") }).press()
        #expect(self.boxes(in: tree).map(\.value) == ["1", "1", "1", "1"])
        #expect(app.menuBar.caches.kilobytes > before)
        let ticked = "Ticked, \(SizeText.of(kilobytes: app.menuBar.caches.kilobytes))"
        #expect(tree.all.contains { $0.label == ticked || $0.value == ticked })
    }

    @Test
    func `a cache that was cleaned says so`() {
        let cache = PanelCache(entry: .cache(.npm), kilobytes: 0, state: .cleaned)
        let tree = AccessibilityTree(PanelCacheRowView(cache: cache, toggle: {}, open: {}), width: 264, height: 24)
        #expect(tree.all.first { $0.role == "AXButton" }?.label == "npm, Cleaned")
    }
}
