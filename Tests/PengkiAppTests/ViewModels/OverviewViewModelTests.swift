import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@MainActor
@Suite("Overview")
struct OverviewViewModelTests {
    private let window = FakeNavigation(.worktrees)
    /// DerivedData the biggest; SwiftPM's builds and cache, the cache bigger;
    /// npm's cache with nothing in it.
    private let scan = FakeScanResults([
        ItemResult(.derivedData, kilobytes: 256),
        ItemResult(.swiftpmBuilds, kilobytes: 64),
        ItemResult(.swiftpmCache, kilobytes: 192),
        ItemResult(.npmCache, kilobytes: 0),
    ])
    private let cleaning = FakeCleaning()
    private let totals = FakeCleaningTotals()
    private let apps = FakeRunningApps()
    private let preferences = Preferences(storage: InMemoryPreferencesStore())
    private let finder = RecordingFileRevealer()
    private let pasteboard = RecordingPasteboard()

    private var overview: OverviewViewModel {
        OverviewViewModel(
            window: self.window,
            scan: self.scan,
            cleaning: self.cleaning,
            totals: self.totals,
            apps: self.apps,
            preferences: self.preferences,
            finder: self.finder,
            pasteboard: self.pasteboard,
        )
    }

    @Test
    func `the opened part is pointed out until another item is selected`() {
        let overview = self.overview
        let part = ItemPart.folder("/w/kite/.build")
        func pointedOut(in item: Item) -> ItemPart? {
            let result = ItemResult(item: item, paths: ["/w/kite/.build"], kilobytes: 1, location: "")
            return overview.pointedOut(in: ScanRow(item: item, state: .measured, result: result))?.line
        }
        overview.open(part, of: .swiftpmBuilds)
        #expect(overview.selection == .swiftpmBuilds)
        #expect(pointedOut(in: .swiftpmBuilds) == part)
        #expect(pointedOut(in: .derivedData) == nil)

        overview.keepSelection()
        overview.select(.swiftpmBuilds)
        #expect(pointedOut(in: .swiftpmBuilds) == part, "the same item")
        overview.select(.derivedData)
        overview.select(.swiftpmBuilds)
        #expect(pointedOut(in: .swiftpmBuilds) == nil)

        overview.open(part, of: .swiftpmBuilds)
        overview.open(nil, of: .swiftpmBuilds)
        #expect(pointedOut(in: .swiftpmBuilds) == nil, "the whole item")
    }

    @Test
    func `a scan's end selects the biggest item, only when nothing is selected`() {
        let overview = self.overview
        overview.selectFirstIfNone()
        #expect(overview.selection == .derivedData)
        overview.select(.swiftpmCache)
        overview.selectFirstIfNone()
        #expect(overview.selection == .swiftpmCache)
    }

    @Test
    func `the arrows move the selection down and up the list in its order, stopping at either end`() {
        let overview = self.overview
        // With nothing selected, Down starts at the top.
        #expect(overview.select(.down) == .derivedData)
        #expect(overview.select(.down) == .swiftpmCache)
        #expect(overview.selection == .swiftpmCache)
        #expect(overview.select(.up) == .derivedData)
        #expect(overview.select(.up) == .derivedData)
        overview.select(.npmCache)
        #expect(overview.select(.down) == .npmCache)
    }

    @Test
    func `by last use, the arrows follow the list's order, the longest unused first`() {
        self.scan.tally = Tally(measured: [
            ItemResult(.derivedData, kilobytes: 256, lastModified: Date(timeIntervalSince1970: 3000)),
            ItemResult(.swiftpmCache, kilobytes: 192, lastModified: Date(timeIntervalSince1970: 1000)),
            ItemResult(.swiftpmBuilds, kilobytes: 64, lastModified: Date(timeIntervalSince1970: 2000)),
        ])
        let overview = self.overview
        overview.order = .lastUse
        #expect(overview.select(.down) == .swiftpmCache)
        #expect(overview.select(.down) == .swiftpmBuilds)
        #expect(overview.select(.down) == .derivedData)
    }

    @Test
    func `the ring's total counts down as a clean deletes an item`() {
        self.scan.tally = Tally(ordered: [
            ScanRow(.derivedData, .cleaning, kilobytes: 100),
            ScanRow(.homebrew, .measured, kilobytes: 5),
        ])
        self.scan.removed = [.derivedData: 30 * 1024]
        #expect(self.overview.leftKilobytes == 75)
        self.scan.removed = [.derivedData: 200 * 1024]
        #expect(self.overview.leftKilobytes == 5, "never below what is left")
    }

    @Test
    func `the ring and the blocks eat what a clean deletes as far as it has got`() {
        let going = ScanRow(.derivedData, .cleaning, kilobytes: 100, takenWhole: true)
        let taken = ScanRow(.npmCache, .cleaned, kilobytes: 40, takenWhole: true)
        self.scan.tally = Tally(ordered: [going, taken], isCleaning: true)
        self.scan.removed = [.derivedData: 50 * 1024]
        let eaten = Dictionary(uniqueKeysWithValues: self.overview.ringBites.map { ($0.item, $0.eaten) })
        #expect(eaten == [.derivedData: 0.5, .npmCache: 2])
        let blocks = Dictionary(uniqueKeysWithValues: self.overview.blockBites.map { ($0.item, $0.eaten) })
        #expect(blocks == eaten)
    }

    @Test
    func `folders the scan didn't measure don't undo the bites of the parts before them`() {
        let parts = ScanRow(.derivedData, .measured, kilobytes: 100)
            .startingClean(of: 25)
            .finishingParts(left: ItemResult(.derivedData, kilobytes: 75), took: 25)
        self.scan.tally = Tally(ordered: [parts.startingClean(of: 0)], isCleaning: true)
        #expect(self.overview.ringBites.map(\.eaten) == [2])
    }

    @Test
    func `while a scan runs, the rows being measured lead the list, by the last scan's size`() {
        self.scan.tally = Tally(ordered: [
            ScanRow(.npmCache, .measured, kilobytes: 10),
            ScanRow(.homebrew, .measuring, kilobytes: 40, previous: 10),
            ScanRow(.derivedData, .measuring, kilobytes: 5, previous: 50),
            ScanRow(.swiftpmCache, .measured, kilobytes: 90),
            ScanRow(.toolCaches, .waiting, kilobytes: 0, previous: 70),
        ])
        // Homebrew counts past DerivedData without passing it: no row moves as it counts.
        #expect(self.overview.rows.map(\.item) == [.derivedData, .homebrew, .swiftpmCache, .npmCache, .toolCaches])
    }

    @Test
    func `sorted by last use, the longest unused lead, after the rows being measured`() {
        let now = Date(timeIntervalSince1970: 1_793_000_000)
        self.scan.statusFacts = StatusText.Facts(now: now)
        let result = { (item: Item, kilobytes: Int64, daysAgo: Double?) in
            ItemResult(
                item: item,
                paths: ["/\(item.rawValue)"],
                kilobytes: kilobytes,
                location: "",
                lastModified: daysAgo.map { now.addingTimeInterval(-$0 * 24 * 3600) },
            )
        }
        let measured = Tally(measured: [
            result(.derivedData, 256, 1),
            result(.swiftpmCache, 192, 60),
            result(.homebrew, 128, nil),
        ])
        self.scan.tally = Tally(ordered: measured.ordered + [ScanRow(.npmCache, .measuring, kilobytes: 8)])
        let overview = self.overview
        #expect(overview.rows.map(\.item) == [.npmCache, .derivedData, .swiftpmCache, .homebrew])
        overview.order = .lastUse
        #expect(overview.rows.map(\.item) == [.npmCache, .swiftpmCache, .derivedData, .homebrew])
    }

    @Test
    func `the list keeps its order for the next launch`() {
        self.overview.order = .lastUse
        #expect(self.preferences.itemsOrder == .lastUse)
        #expect(self.overview.order == .lastUse, "a new window's list starts in the saved order")
    }

    @Test
    func `only the row being cleaned reads what its delete has removed`() {
        self.scan.removed = [.derivedData: 128 * 1024]
        let overview = self.overview
        #expect(overview.removedBytes(of: ScanRow(.derivedData, .cleaning, kilobytes: 256)) == 128 * 1024)
        #expect(overview.removedBytes(of: ScanRow(.derivedData, .measured, kilobytes: 256)) == 0)
    }

    @Test
    func `clean marked asks to clean the ticked items and keeps the selection`() async {
        let overview = self.overview
        overview.select(.npmCache)
        await overview.clean([.derivedData, .swiftpmCache])
        #expect(self.cleaning.requests == [[.derivedData, .swiftpmCache]])
        #expect(overview.selection == .npmCache)
    }

    @Test
    func `the inspector asks to clean an item's ticked parts and to put an item back`() async {
        let overview = self.overview
        await overview.cleanMarkedParts(of: .derivedData)
        await overview.putBack(.swiftpmCache)
        #expect(self.cleaning.partsRequests == [.derivedData])
        #expect(self.cleaning.putBacks == [.swiftpmCache])
        #expect(self.cleaning.requests.isEmpty)
    }

    @Test
    func `the inspector's Put Back waits until nothing else has the rows`() {
        let overview = self.overview
        #expect(overview.canPutBack)
        self.scan.canBeginCleaning = false
        #expect(!overview.canPutBack)
    }

    @Test
    func `Reveal in Finder opens Finder on the one folder chosen, with a ~ in the menu`() {
        let overview = self.overview
        let atlas = "/Users/someone/w/Atlas/.build"
        let kite = "/Users/someone/w/kite-1/.build"
        let result = ItemResult(item: .swiftpmBuilds, paths: [atlas, kite], kilobytes: 3, location: "")
        #expect(overview.revealMenu(of: result).choices.map(\.place) == ["~/w/Atlas/.build", "~/w/kite-1/.build"])
        overview.reveal(kite)
        #expect(self.finder.revealed == [kite])
    }

    @Test
    func `Copy Path copies the folder's whole path, without a ~`() {
        self.overview.copyPath("/Users/someone/w/kite-1/.build")
        #expect(self.pasteboard.copied == ["/Users/someone/w/kite-1/.build"])
        #expect(self.finder.revealed.isEmpty)
    }

    @Test
    func `the status line says what the scan found, what is open, and what this session cleaned`() {
        let overview = self.overview
        #expect(overview.statusLine == "Not scanned yet.")
        let now = Date()
        self.scan.statusFacts = StatusText.Facts(measured: 4, items: 4, lastScan: now, now: now)
        #expect(overview.statusLine.hasPrefix("Scanned just now, 4 items."))
        self.totals.trashedThisSession = 1024
        #expect(overview.statusLine.hasSuffix("\(SizeText.of(kilobytes: 1024)) moved to Trash this session."))
        #expect(overview.subtitle.hasPrefix(overview.statusLine))
    }

    @Test
    func `a row and a part say when they were last used, by the scan's clock and what is open`() {
        let now = Date(timeIntervalSince1970: 1_793_000_000)
        let lastWeek = now.addingTimeInterval(-7 * 24 * 3600)
        self.scan.statusFacts = StatusText.Facts(now: now)
        let result = ItemResult(item: .derivedData, paths: ["/dd"], kilobytes: 64, location: "", lastModified: lastWeek)
        var row = ScanRow(item: .derivedData)
        row.state = .measured
        row.result = result
        let overview = self.overview
        let used = "used \(StatusText.relative(lastWeek, to: now))"
        #expect(overview.lastUse(of: row).text == used)
        #expect(overview.lastUse(of: .moduleCache, in: result).text == nil)
        self.apps.running = [.xcode]
        #expect(overview.lastUse(of: row).text == "in use now")
        #expect(overview.lastUse(of: .moduleCache, in: result).text == "in use now")
    }

    @Test
    func `a row turns unused after Settings' days`() {
        let now = Date(timeIntervalSince1970: 1_793_000_000)
        self.scan.statusFacts = StatusText.Facts(now: now)
        var row = ScanRow(item: .swiftpmBuilds)
        row.state = .measured
        row.result = ItemResult(
            item: .swiftpmBuilds,
            paths: ["/w/Atlas/.build"],
            kilobytes: 64,
            location: "",
            lastModified: now.addingTimeInterval(-60 * 24 * 3600),
        )
        let overview = self.overview
        self.preferences.staleDays = 90
        #expect(overview.lastUse(of: row).recency == .recent)
        self.preferences.staleDays = 60
        #expect(overview.lastUse(of: row).recency == .unused)
    }
}
