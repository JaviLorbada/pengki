import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// The overview with one cache on show, picked in the sidebar or the chart.
@MainActor
@Suite("One cache on show")
struct OverviewViewModelCacheTests {
    private let window = FakeNavigation(.overview)
    /// Every item of Swift packages, one of them with nothing to clean, and
    /// two of Xcode's six.
    private let scan = FakeScanResults([
        ItemResult(.derivedData, kilobytes: 256),
        ItemResult(.deviceSupport, kilobytes: 32),
        ItemResult(.swiftpmBuilds, kilobytes: 64),
        ItemResult(.swiftpmCache, kilobytes: 192),
        ItemResult(.sourcePackages, kilobytes: 0),
        ItemResult(.npmCache, kilobytes: 0),
    ])

    private func overview() -> OverviewViewModel {
        OverviewViewModel(
            window: self.window,
            scan: self.scan,
            cleaning: FakeCleaning(),
            totals: FakeCleaningTotals(),
            apps: FakeRunningApps(),
            preferences: Preferences(storage: InMemoryPreferencesStore()),
            finder: RecordingFileRevealer(),
            pasteboard: RecordingPasteboard(),
        )
    }

    // MARK: The list

    @Test
    func `a cache lists all its items and no other, those with nothing to clean too`() {
        let overview = self.overview()
        self.window.show(.cache(.swiftPackages))
        #expect(overview.rows.map(\.item) == [.swiftpmCache, .swiftpmBuilds, .sourcePackages])
        #expect(overview.itemsNote == "3, largest first")
        self.window.show(.cache(.npm))
        #expect(overview.rows.map(\.item) == [.npmCache])
        #expect(overview.itemsNote == "1")
        self.window.show(.overview)
        #expect(overview.rows.count == 6)
    }

    @Test
    func `while a scan runs, a cache's list has what is waiting too, and counts only its own`() {
        self.scan.statusFacts = StatusText.Facts(isScanning: true, measured: 2, items: 5)
        self.scan.tally = Tally(ordered: [
            ScanRow(.derivedData, .measured, kilobytes: 90),
            ScanRow(.swiftpmCache, .measured, kilobytes: 40),
            ScanRow(.swiftpmBuilds, .measuring, kilobytes: 5),
            ScanRow(.sourcePackages, .waiting, kilobytes: 0),
            ScanRow(.homebrew, .waiting, kilobytes: 0),
        ])
        let overview = self.overview()
        self.window.show(.cache(.swiftPackages))
        #expect(overview.rows.map(\.item) == [.swiftpmBuilds, .swiftpmCache, .sourcePackages])
        #expect(overview.itemsNote == "1 of 3 measured")
        #expect(overview.statusLine == "Scanning, 2 of 5 items measured.", "the scan's own progress stays whole")
    }

    @Test
    func `items Settings leaves out are named under their cache, or counted when many`() {
        let overview = self.overview()
        #expect(overview.leftOutNote == nil, "the overview, as before")
        self.window.show(.cache(.swiftPackages))
        #expect(overview.leftOutNote == nil)
        self.window.show(.cache(.homebrew))
        #expect(overview.rows.isEmpty)
        #expect(overview.leftOutNote == "Not scanned: \(Item.homebrew.name). Choose what to scan in Settings.")
        self.window.show(.cache(.npm))
        #expect(overview.leftOutNote == "Not scanned: \(Item.nodeModules.name). Choose what to scan in Settings.")
        self.window.show(.cache(.xcode))
        #expect(overview.leftOutNote == "Not scanned: 4 items. Choose what to scan in Settings.")
        self.scan.statusFacts.startupError = "HOME is not set."
        #expect(overview.leftOutNote == nil, "it isn't Settings then, and the status line says what it is")
    }

    @Test
    func `the status line counts the cache's items, but tells a stopped scan whole`() {
        let now = Date()
        let overview = self.overview()
        self.window.show(.cache(.npm))
        self.scan.statusFacts = StatusText.Facts(measured: 6, items: 6, lastScan: now, now: now)
        #expect(overview.statusLine.hasPrefix("Scanned just now, 1 item."))
        self.scan.statusFacts = StatusText.Facts(measured: 4, items: 6, notMeasured: 2, lastScan: now, now: now)
        #expect(overview.statusLine.hasPrefix("Stopped after 4 of 6 items."))
    }

    // MARK: The selection

    @Test
    func `a cache opens with its biggest item selected, and the overview keeps it`() {
        let overview = self.overview()
        overview.select(.derivedData)
        self.window.show(.cache(.swiftPackages))
        #expect(overview.selection == .swiftpmCache)
        overview.keepSelection()
        self.window.show(.overview)
        overview.keepSelection()
        #expect(overview.selection == .swiftpmCache)
        // Nothing of npm's can be cleaned: its row is still selected.
        self.window.show(.cache(.npm))
        #expect(overview.selection == .npmCache)
        self.window.show(.cache(.homebrew))
        #expect(overview.selection == nil, "nothing is listed")
    }

    @Test
    func `an item of the cache already selected stays so`() {
        let overview = self.overview()
        overview.select(.swiftpmBuilds)
        self.window.show(.cache(.swiftPackages))
        #expect(overview.selection == .swiftpmBuilds)
    }

    @Test
    func `once a clean takes the biggest item, it stays selected, for its Put Back`() {
        let overview = self.overview()
        self.window.show(.cache(.swiftPackages))
        overview.keepSelection()
        self.scan.tally = Tally(ordered: [
            ScanRow(.swiftpmCache, .cleaned, kilobytes: 192),
            ScanRow(.swiftpmBuilds, .measured, kilobytes: 64),
        ])
        #expect(overview.selection == .swiftpmCache)
    }

    /// A scan's rows after Settings took DerivedData out of it.
    private func scanWithoutDerivedData() {
        self.scan.tally = Tally(measured: [
            ItemResult(.deviceSupport, kilobytes: 32),
            ItemResult(.swiftpmCache, kilobytes: 192),
        ])
    }

    @Test
    func `an item a scan leaves out gives way to its cache's biggest`() {
        let overview = self.overview()
        overview.select(.derivedData)
        self.scanWithoutDerivedData()
        self.window.show(.cache(.xcode))
        #expect(overview.selection == .deviceSupport)
    }

    @Test
    func `on the overview, an item a scan leaves out gives way to the biggest of all`() {
        let overview = self.overview()
        overview.select(.derivedData)
        self.scanWithoutDerivedData()
        #expect(overview.selection == nil)
        overview.selectFirstIfNone()
        #expect(overview.selection == .swiftpmCache)
    }

    @Test
    func `what a scan brings to an empty cache stays selected once a clean takes it`() {
        let overview = self.overview()
        self.scan.tally = Tally(measured: [ItemResult(.npmCache, kilobytes: 16)])
        self.window.show(.cache(.xcode))
        overview.keepSelection()
        #expect(overview.selection == nil)
        self.scan.tally = Tally(measured: [
            ItemResult(.derivedData, kilobytes: 256),
            ItemResult(.deviceSupport, kilobytes: 32),
        ])
        overview.selectFirstIfNone()
        self.scan.tally = Tally(ordered: [
            ScanRow(.derivedData, .cleaned, kilobytes: 256),
            ScanRow(.deviceSupport, .measured, kilobytes: 32),
        ])
        #expect(overview.selection == .derivedData)
    }

    @Test
    func `the arrows stay within the cache`() {
        let overview = self.overview()
        self.window.show(.cache(.swiftPackages))
        #expect(overview.select(.up) == .swiftpmCache)
        #expect(overview.select(.down) == .swiftpmBuilds)
        #expect(overview.select(.down) == .sourcePackages)
        #expect(overview.select(.down) == .sourcePackages)
    }

    // MARK: Picks from the ring, its legend and the blocks

    @Test
    func `picking a family opens its cache, and picking it again goes back to them all`() {
        let overview = self.overview()
        overview.pick(.swiftPackages)
        #expect(self.window.screen == .cache(.swiftPackages))
        overview.pick(.npm)
        #expect(self.window.screen == .cache(.npm))
        overview.pick(.npm)
        #expect(self.window.screen == .overview)
    }

    @Test
    func `picking an item selects it, and opens its cache only when another one is on show`() {
        let overview = self.overview()
        overview.select(.derivedData)
        #expect(self.window.screen == .overview)
        self.window.show(.cache(.swiftPackages))
        overview.select(.swiftpmBuilds)
        #expect(self.window.screen == .cache(.swiftPackages))
        overview.select(.deviceSupport)
        #expect(self.window.screen == .cache(.xcode))
        #expect(overview.selection == .deviceSupport)
    }

    @Test
    func `the chart draws the cache on show in full, whichever of its items is selected`() {
        let overview = self.overview()
        overview.select(.swiftpmBuilds)
        #expect(!overview.isShown(.swiftpmCache))
        self.window.show(.cache(.swiftPackages))
        #expect(overview.isShown(.swiftpmCache) && overview.isShown(.swiftpmBuilds))
        #expect(!overview.isShown(.derivedData))
        #expect(!overview.isListed(.derivedData))
    }
}
