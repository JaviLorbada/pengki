import AppKit
import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// What VoiceOver finds in the menu bar panel for the caches and Clean.
@MainActor
@Suite("Menu bar panel's rows")
struct PanelCacheRowTests {
    private let fake = FakeApp()

    private func panel() -> (AppCoordinator, AccessibilityTree) {
        let app = self.fake.app()
        app.showResults(sampleResults)
        return (app, AccessibilityTree(MenuBarPanelView().environment(models: app), width: 328, height: 480))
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
    func `a press anywhere on a row ticks it, and Clean's size follows`() throws {
        let (app, tree) = self.panel()
        let rows = tree.all.filter { ["AXCheckBox", "AXButton"].contains($0.role) }.prefix(6)
        #expect(rows.allSatisfy { $0.frame.width == 196 }, "as wide as the ring leaves it")
        #expect(rows.map(\.frame.height) == [24, 37, 24, 24, 24, 24])
        let before = app.menuBar.cleanTitle
        try #require(self.boxes(in: tree).first { $0.label.hasPrefix("npm") }).press()
        #expect(self.boxes(in: tree).map(\.value) == ["1", "1", "1", "1"])
        #expect(app.menuBar.cleanTitle != before)
        #expect(tree.all.contains { $0.role == "AXButton" && $0.label == app.menuBar.cleanTitle })
    }

    @Test
    func `a cache that was cleaned says so`() {
        let cache = PanelCache(entry: .cache(.npm), kilobytes: 0, state: .cleaned)
        let tree = AccessibilityTree(PanelCacheRowView(cache: cache, toggle: {}, open: {}), width: 196, height: 24)
        #expect(tree.all.first { $0.role == "AXButton" }?.label == "npm, Cleaned")
    }

    @Test
    func `a row fits beside the ring: hundreds of gigabytes behind a tick, tens behind Open…`() {
        let fits = { (entry: PanelEntry, kilobytes: Int64, state: PanelCache.State) in
            let cache = PanelCache(entry: entry, kilobytes: kilobytes, state: state)
            return NSHostingView(rootView: PanelCacheRowView(cache: cache, toggle: {}, open: {}).fixedSize())
                .fittingSize
                .width <= 180
        }
        for entry in PanelEntry.allCases {
            #expect(fits(entry, 0, .cleaned), "\(entry)")
            #expect(
                entry.comesBack ? fits(entry, 877_900_000, .box(isOn: true)) : fits(entry, 87_790_000, .opens),
                "\(entry)",
            )
        }
    }

    @Test
    func `with everything cleaned, the ring says there is nothing to clean`() {
        let words = { (state: ScanRow.State) in
            let caches = PanelCaches(Tally(ordered: [ScanRow(.npmCache, state, kilobytes: 1000)]), chosen: nil)
            return AccessibilityTree(
                PanelRingView(caches: caches) { RingMeal(bites: [], isCleaning: false, cleanNumber: 0) }
                    .environment(FakeApp().app().ringBites),
                width: 100,
                height: 100,
            )
            .all
            .map { $0.label.isEmpty ? $0.value : $0.label }
        }
        #expect(words(.cleaned).contains("Nothing to clean"))
        #expect(words(.measured).contains { $0.contains("reclaimable") })
    }
}
