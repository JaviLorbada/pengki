import CoreGraphics
import Testing
@testable import PengkiApp
@testable import PengkiKit

/// How often a clean draws the window again. The bites stand still meanwhile.
@MainActor
@Suite("What a clean draws, end to end")
struct CleanDrawsFlowTests {
    private let fake = FakeApp()

    @Test
    func `each item draws the window once as it starts and once as it ends, at most`() async {
        self.fake.writeFourItems()
        let app = await self.fake.scannedApp()
        let items = app.scan.tally.live.map(\.item)
        app.marks.markAll(in: nil)
        var draws = 0
        let view = DrawnView(CleanReaderView(app: app) { draws += 1 }, width: 40, height: 40)
        draws = 0

        await app.cleaning.performClean(items, mode: .trash)
        _ = view.picture()
        #expect(app.scan.rows.values.count(where: \.canPutBack) == items.count)
        // And once as the whole clean starts, and once as it ends.
        #expect(draws <= 2 * items.count + 2)
    }

    @Test
    func `the last item's end and the clean's are drawn together`() {
        let app = self.fake.app()
        app.showResults([ItemResult(.npmCache, kilobytes: 64)])
        _ = app.scan.beginCleaning()
        app.scan.startCleaning(.npmCache)
        var draws = 0
        let view = DrawnView(CleanReaderView(app: app) { draws += 1 }, width: 40, height: 40)
        _ = view.picture()
        draws = 0

        app.scan.finishCleaning(.npmCache, outcome: CleanOutcome(item: .npmCache, mode: .trash))
        app.scan.endCleaning(warnings: [])
        _ = view.picture()
        #expect(draws == 1)
    }
}
