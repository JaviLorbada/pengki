import CoreGraphics
import PengkiKit
import Testing
@testable import PengkiApp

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
    func `the end of a clean from the panel is drawn with that of its last item`() async {
        self.fake.writeFourItems()
        let app = await self.fake.scannedApp()
        let items = app.menuBar.caches.items.count
        var endedEarly = 0
        var ends = 0
        let view = DrawnView(
            CleanReaderView(app: app) {
                // Read in every draw, for its change to draw again.
                let isCleaning = app.scan.isCleaning
                let cleaned = app.scan.rows.values.count { $0.state == .cleaned }
                endedEarly += cleaned == items && isCleaning ? 1 : 0
                ends += cleaned == items && !isCleaning ? 1 : 0
            },
            width: 40,
            height: 40,
        )

        await app.menuBar.clean()
        _ = view.picture()
        #expect(endedEarly == 0)
        #expect(ends == 1)
    }

    @Test(arguments: [true, false])
    func `a clean's end moves only when the panel cleans, whose window stays still`(isPanel: Bool) async {
        self.fake.writeFourItems()
        let app = await self.fake.scannedApp()
        var moves: [Bool] = []
        let view = DrawnView(CleanEndView(scan: app.scan) { moves.append($0) }, width: 40, height: 40)

        if isPanel {
            await app.menuBar.clean()
        } else {
            await app.cleaning.performClean([.npmCache], mode: .trash)
        }
        _ = view.picture()
        #expect(moves.last == (isPanel && !Motion.reduced))
    }
}
