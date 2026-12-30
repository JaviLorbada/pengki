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
    private let window = FakeNavigation(.worktrees)

    private var menuBar: MenuBarViewModel {
        MenuBarViewModel(scan: self.scan, results: self.results, cleaning: self.cleaning, window: self.window)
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
        #expect(self.cleaning.requests.isEmpty)
        #expect(self.window.screen == .worktrees)
    }

    @Test
    func `Clean hands what is ticked to the window, and the ticks stay though others are now the biggest`() async {
        let menuBar = self.menuBar
        await menuBar.clean()
        #expect(self.cleaning.requests == [[.derivedData, .swiftpmCache, .toolCaches]])
        #expect(self.window.screen == .overview)

        self.results.tally = Tally(measured: [ItemResult(.npmCache, kilobytes: 1_000_000)])
        #expect(menuBar.caches.ticked == [.xcode, .swiftPackages, .otherTools])
        #expect(!menuBar.canClean)
    }

    @Test
    func `a question the window already asks comes first`() async {
        self.cleaning.canAsk = false
        await self.menuBar.clean()
        #expect(self.window.screen == .overview)
        #expect(self.cleaning.requests.isEmpty)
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
}
