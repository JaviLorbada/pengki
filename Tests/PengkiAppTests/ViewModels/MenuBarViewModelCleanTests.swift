import PengkiKit
import Testing
@testable import PengkiApp

/// The panel's ticks, and cleaning what is ticked.
@MainActor
@Suite("Menu bar panel, cleaning")
struct MenuBarViewModelCleanTests {
    private let results = FakeScanResults([
        ItemResult(.derivedData, kilobytes: 8_000_000),
        ItemResult(.swiftpmCache, kilobytes: 3_000_000),
        ItemResult(.npmCache, kilobytes: 1_000_000),
        ItemResult(.toolCaches, kilobytes: 2_000_000),
    ])
    private let scan = FakeScanning()
    private let cleaning = FakePanelCleaning()
    private let apps = FakeRunningApps()
    private let window = FakeNavigation(.worktrees)

    private var menuBar: MenuBarViewModel {
        MenuBarViewModel(
            scan: self.scan,
            results: self.results,
            cleaning: self.cleaning,
            apps: self.apps,
            window: self.window,
        )
    }

    @Test
    func `a tick changes what Clean says it takes`() {
        let menuBar = self.menuBar
        #expect(menuBar.cleanTitle == "Clean \(SizeText.of(kilobytes: 13_000_000))")
        menuBar.toggle(.xcode)
        #expect(menuBar.cleanTitle == "Clean \(SizeText.of(kilobytes: 5_000_000))")
    }

    @Test
    func `with nothing ticked there is nothing to clean`() async {
        let menuBar = self.menuBar
        for family in menuBar.caches.ticked {
            menuBar.toggle(family)
        }
        #expect(menuBar.cleanTitle == "Clean")
        #expect(!menuBar.canClean)
        await menuBar.clean()
        #expect(self.cleaning.trashed.isEmpty)
        #expect(self.window.screen == .worktrees)
    }

    @Test
    func `Clean moves what is ticked to the Trash with no window, and the ticks stay for the next time`() async {
        let menuBar = self.menuBar
        #expect(menuBar.note == "What you clean goes to the Trash.")
        await menuBar.clean()
        #expect(self.cleaning.trashed == [[.derivedData, .swiftpmCache, .toolCaches]])
        #expect(self.cleaning.requests.isEmpty)
        #expect(self.window.screen == .worktrees)

        self.results.tally = Tally(measured: [ItemResult(.npmCache, kilobytes: 1_000_000)])
        #expect(menuBar.caches.ticked == [.xcode, .swiftPackages, .otherTools])
        #expect(!menuBar.canClean)
    }

    @Test
    func `with nothing left here, it says what the window can still clean`() {
        let menuBar = self.menuBar
        let cleaned = ScanRow(.npmCache, .cleaned, kilobytes: 1000)
        let homebrew = ScanRow(.homebrew, .measured, kilobytes: 900)
        let simulators = ScanRow(.simulators, .measured, kilobytes: 500)
        for (rows, note) in [
            ([cleaned, homebrew], "Open Pengki to clean Homebrew's old versions."),
            ([cleaned, simulators], "Open Pengki to clean simulators without a runtime."),
            (
                [cleaned, simulators, homebrew],
                "Open Pengki to clean simulators without a runtime and Homebrew's old versions.",
            ),
            ([cleaned], "What you clean goes to the Trash."),
            ([ScanRow(.npmCache, .measured, kilobytes: 1000), homebrew], "What you clean goes to the Trash."),
        ] {
            self.results.tally = Tally(ordered: rows)
            #expect(menuBar.note == note)
        }
    }

    @Test
    func `with Xcode open, what needs it closed is asked about in the window, and Clean says so before`() async {
        let menuBar = self.menuBar
        self.apps.running = [.xcode]
        #expect(menuBar.cleanTitle == "Clean \(SizeText.of(kilobytes: 13_000_000))…")
        #expect(menuBar.note == "Xcode is open, so Clean asks first.")
        await menuBar.clean()
        #expect(self.cleaning.requests == [[.derivedData, .swiftpmCache, .toolCaches]])
        #expect(self.cleaning.trashed.isEmpty)
        #expect(self.window.screen == .overview)

        menuBar.toggle(.xcode)
        #expect(menuBar.cleanTitle == "Clean \(SizeText.of(kilobytes: 5_000_000))")
        await menuBar.clean()
        #expect(self.cleaning.trashed == [[.swiftpmCache, .toolCaches]], "the rest doesn't need it closed")
    }

    @Test
    func `what the clean left alone, the window says`() async {
        self.cleaning.onTrash = { [cleaning] in
            cleaning.canAsk = false
        }
        await self.menuBar.clean()
        #expect(self.window.screen == .overview)
    }

    @Test
    func `a question the window already asks comes first`() async {
        self.cleaning.canAsk = false
        await self.menuBar.clean()
        #expect(self.window.screen == .overview)
        #expect(self.cleaning.requests.isEmpty)
        #expect(self.cleaning.trashed.isEmpty)
    }

    @Test
    func `while a scan counts, Clean waits and says no size, and the ticks can change`() {
        let menuBar = self.menuBar
        self.scan.isScanning = true
        self.results.canBeginCleaning = false
        #expect(menuBar.cleanTitle == "Clean")
        #expect(!menuBar.canClean)
        menuBar.toggle(.npm)
        #expect(menuBar.caches.ticked.contains(.npm))
    }

    @Test
    func `while a clean runs, it says so and the ticks stay`() {
        let menuBar = self.menuBar
        self.results.isCleaning = true
        self.results.canBeginCleaning = false
        #expect(menuBar.cleanTitle != "Cleaning…", "the window is putting something back")
        self.results.tally = Tally(ordered: [ScanRow(.derivedData, .cleaning, kilobytes: 8_000_000)])
        #expect(menuBar.cleanTitle == "Cleaning…")
        #expect(!menuBar.canClean)
        menuBar.toggle(.npm)
        #expect(!menuBar.caches.ticked.contains(.npm))
    }

    @Test
    func `after a clean, Put Back is in Clean's place, with how much went, until it is back`() async {
        let menuBar = self.menuBar
        #expect(!menuBar.offersPutBack)
        self.cleaning.inTrash = 12_000_000
        #expect(!menuBar.offersPutBack, "the window cleaned that")
        await menuBar.clean()
        #expect(menuBar.offersPutBack)
        #expect(menuBar.statusLine == "\(SizeText.of(kilobytes: 12_000_000)) is in the Trash.")
        #expect(menuBar.note == "Empty it to get the space back.")
        #expect(!menuBar.showsScanNow)

        self.results.canBeginCleaning = false
        #expect(!menuBar.canPutBack)
        self.results.canBeginCleaning = true
        await menuBar.putBack()
        #expect(self.cleaning.putBacks == [[.derivedData, .swiftpmCache, .toolCaches]])
        #expect(!menuBar.offersPutBack)
        #expect(menuBar.statusLine == "Not scanned yet.")
        #expect(menuBar.showsScanNow)
    }

    @Test
    func `a tick changed after a clean brings Clean back`() async {
        let menuBar = self.menuBar
        self.cleaning.inTrash = 12_000_000
        await menuBar.clean()
        menuBar.toggle(.npm)
        #expect(!menuBar.offersPutBack)
        #expect(menuBar.canClean)
    }

    @Test(arguments: [true, false])
    func `the window opens only for what couldn't be put back`(cameBack: Bool) async {
        let menuBar = self.menuBar
        self.cleaning.inTrash = 12_000_000
        await menuBar.clean()
        self.window.show(.worktrees)
        self.cleaning.canAsk = cameBack
        await menuBar.putBack()
        #expect(self.window.screen == (cameBack ? .worktrees : .overview))
    }

    @Test
    func `the ring counts on the rest of a row going only while the panel's own clean runs`() async {
        let rows = [
            ScanRow(.derivedData, .measured, kilobytes: 60),
            ScanRow(.compilationCache, .measured, kilobytes: 40),
        ]
        let results = FakeScanResults()
        results.tally = Tally(ordered: rows)
        let cleaning = FakePanelCleaning()
        let menuBar = MenuBarViewModel(results: results, cleaning: cleaning)
        var takesAll: [Bool] = []
        cleaning.onTrash = {
            results.tally = Tally(ordered: [rows[0].startingClean(of: nil), rows[1]], isCleaning: true)
            takesAll = menuBar.meal.bites.map { !$0.isPart }
        }
        await menuBar.clean()
        #expect(takesAll == [true])
        // The same moment of a clean of one item from the window.
        #expect(menuBar.meal.bites.map(\.isPart) == [true])
    }
}
