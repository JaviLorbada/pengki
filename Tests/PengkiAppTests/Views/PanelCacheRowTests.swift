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
    func `each cache is a checkbox with its name and size, and what the panel can't clean isn't there`() {
        let (app, tree) = self.panel()
        let size = { (family: Family) in
            SizeText.of(kilobytes: app.scan.tally.kilobytes(of: family.items.filter { !$0.cleanedByItsTool }))
        }
        let families: [Family] = [.xcode, .swiftPackages, .npm, .otherTools]
        #expect(self.boxes(in: tree).map(\.label) == families.map { "\($0.name), \(size($0))" })
        #expect(self.boxes(in: tree).map(\.value) == ["1", "1", "0", "1"])
        #expect(!tree.all.contains { $0.label.contains("Homebrew") || $0.label.contains("Simulators") })
    }

    @Test
    func `a press anywhere on a row ticks it, and Clean's size follows`() throws {
        let (app, tree) = self.panel()
        let rows = tree.all.filter { ["AXCheckBox", "AXButton"].contains($0.role) }.prefix(4)
        #expect(rows.allSatisfy { $0.frame.width == 196 }, "as wide as the ring leaves it")
        #expect(rows.map(\.frame.height) == [24, 24, 24, 24])
        let before = app.menuBar.cleanTitle
        try #require(self.boxes(in: tree).first { $0.label.hasPrefix("npm") }).press()
        #expect(self.boxes(in: tree).map(\.value) == ["1", "1", "1", "1"])
        #expect(app.menuBar.cleanTitle != before)
        #expect(tree.all.contains { $0.role == "AXButton" && $0.label == app.menuBar.cleanTitle })
    }

    @Test
    func `a cache that was cleaned says so`() {
        let cache = PanelCache(family: .npm, kilobytes: 0, state: .cleaned)
        let tree = AccessibilityTree(PanelCacheRowView(cache: cache, toggle: {}, open: {}), width: 196, height: 24)
        #expect(tree.all.first { $0.role == "AXButton" }?.label == "npm, Cleaned")
    }

    @Test
    func `a row fits beside the ring: hundreds of gigabytes behind a tick`() {
        let fits = { (family: Family, kilobytes: Int64, state: PanelCache.State) in
            let cache = PanelCache(family: family, kilobytes: kilobytes, state: state)
            return NSHostingView(rootView: PanelCacheRowView(cache: cache, toggle: {}, open: {}).fixedSize())
                .fittingSize
                .width <= 180
        }
        for family in PanelCaches.families {
            #expect(fits(family, 0, .cleaned), "\(family)")
            #expect(fits(family, 877_900_000, .box(isOn: true)), "\(family)")
        }
    }

    @Test
    func `a row looks the same while a clean runs, or its mark would flash as the clean ends`() {
        let drawn = { (isOn: Bool, canTick: Bool) in
            let cache = PanelCache(family: .npm, kilobytes: 3_200_000, state: .box(isOn: isOn))
            return DrawnView(
                PanelCacheRowView(cache: cache, toggle: {}, open: {}).disabled(!canTick),
                width: 196,
                height: 24,
            )
            .picture()
        }
        #expect(drawn(true, false) == drawn(true, true))
        #expect(drawn(false, false) == drawn(false, true))
        #expect(drawn(true, true) != drawn(false, true), "it draws something")
    }

    @Test
    func `with everything cleaned, the ring says there is nothing to clean`() {
        let words = { (state: ScanRow.State, homebrew: Int64) in
            let rows = [ScanRow(.npmCache, state, kilobytes: 1000), ScanRow(.homebrew, .measured, kilobytes: homebrew)]
            let caches = PanelCaches(Tally(ordered: rows), chosen: nil)
            return AccessibilityTree(
                PanelRingView(caches: caches, cleanNumber: 0) { RingMeal(bites: [], isCleaning: false, cleanNumber: 0) }
                    .environment(FakeApp().app().ringBites),
                width: 100,
                height: 100,
            )
            .all
            .map { $0.label.isEmpty ? $0.value : $0.label }
        }
        #expect(words(.cleaned, 0).contains("Nothing to clean"))
        #expect(words(.cleaned, 900).contains("Nothing to clean here"), "the window still has Homebrew")
        #expect(words(.measured, 900).contains { $0.contains("reclaimable") })
    }
}
