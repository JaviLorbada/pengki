import Testing
@testable import PengkiApp
@testable import PengkiKit

/// What the list's rows offer of the cleans from before the last scan.
@MainActor
@Suite("Overview, earlier cleans")
struct OverviewViewModelPutBackTests {
    private let cleaning = FakeCleaning()

    private let window = FakeNavigation()

    private var overview: OverviewViewModel {
        OverviewViewModel(
            window: self.window,
            scan: FakeScanResults([ItemResult(.derivedData, kilobytes: 256), ItemResult(.npmCache, kilobytes: 0)]),
            cleaning: self.cleaning,
            totals: FakeCleaningTotals(),
            apps: FakeRunningApps(),
            preferences: Preferences(storage: InMemoryPreferencesStore()),
            finder: RecordingFileRevealer(),
            pasteboard: RecordingPasteboard(),
        )
    }

    @Test
    func `a row's Put Back selects its item and puts back the last of its earlier cleans`() async {
        let overview = self.overview
        self.cleaning.earlier[.npmCache] = [2, 1].map { EarlierClean(id: $0, outcomes: [], sizes: [:]) }
        await overview.putBackLastClean(of: .npmCache)
        #expect(self.cleaning.earlierPutBacks == [2])
        #expect(overview.selection == .npmCache)
    }

    @Test
    func `a row has an earlier clean to put back only once it is measured`() {
        let overview = self.overview
        self.cleaning.earlier[.npmCache] = [EarlierClean(id: 1, outcomes: [], sizes: [:])]
        #expect(overview.hasEarlierClean(ScanRow(.npmCache, .measured, kilobytes: 0)))
        #expect(!overview.hasEarlierClean(ScanRow(.npmCache, .measuring, kilobytes: 0)))
        #expect(!overview.hasEarlierClean(ScanRow(.homebrew, .measured, kilobytes: 0)))
    }

    /// An earlier clean of one folder, of a size, or of one not known.
    private func clean(_ id: Int, of item: Item, kilobytes: Int64?) -> EarlierClean {
        var outcome = CleanOutcome(item: item, mode: .trash)
        outcome.removed = [CleanOutcome.Removed(original: "/Users/someone/\(id)", trashed: "/Trash/\(id)")]
        return EarlierClean(id: id, outcomes: [outcome], sizes: kilobytes.map { ["/Users/someone/\(id)": $0] } ?? [:])
    }

    @Test
    func `a note above the list says how much can be put back, and goes to the last item cleaned`() {
        let overview = self.overview
        #expect(overview.earlierCleansNote == nil)
        #expect(overview.selectLastCleaned() == nil)
        self.cleaning.earlier = [
            .derivedData: [self.clean(1, of: .derivedData, kilobytes: 2048)],
            .npmCache: [self.clean(2, of: .npmCache, kilobytes: 1024)],
        ]
        self.cleaning.earlierCleanedItems = [.npmCache, .derivedData]
        #expect(overview.earlierCleansNote == "3 MB from earlier can be put back")
        #expect(overview.selectLastCleaned() == .npmCache)
        #expect(overview.selection == .npmCache)

        self.window.show(.cache(.xcode))
        #expect(overview.earlierCleansNote == "2 MB from earlier can be put back", "only what a cache's list shows")
        #expect(overview.selectLastCleaned() == .derivedData)
    }

    @Test
    func `without every size it counts the folders`() {
        self.cleaning.earlier[.derivedData] = [
            self.clean(1, of: .derivedData, kilobytes: 2048), self.clean(2, of: .derivedData, kilobytes: nil),
        ]
        self.cleaning.earlierCleanedItems = [.derivedData]
        #expect(self.overview.earlierCleansNote == "2 folders from earlier can be put back")
    }
}
