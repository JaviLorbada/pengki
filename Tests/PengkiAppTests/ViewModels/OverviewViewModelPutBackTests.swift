import PengkiKit
import Testing
@testable import PengkiApp

/// What the list's rows offer of the cleans from before the last scan.
@MainActor
@Suite("Overview, earlier cleans")
struct OverviewViewModelPutBackTests {
    private let cleaning = FakeCleaning()

    private var overview: OverviewViewModel {
        OverviewViewModel(
            window: FakeNavigation(),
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
}
