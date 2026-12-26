import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

/// What an item's start in a clean costs the window: every change to the rows
/// draws most of it again.
@MainActor
@Suite("An item's start in a clean")
struct ScanModelItemStartTests {
    private let scan: ScanModel
    private let items: [Item]

    init() {
        let scan = FakeApp().scanModel()
        scan.showResults(sampleResults.filter { scan.scanOrder.contains($0.item) })
        self.scan = scan
        self.items = scan.tally.live.map(\.item)
    }

    @Test
    func `an item starts in one change to the rows`() throws {
        let item = try #require(self.items.first)
        #expect(self.scan.beginCleaning() != nil)
        let changes = ChangeCount { [scan] in
            _ = scan.rows
        }

        self.scan.startCleaning(item, kilobytes: 5)
        #expect(changes.count == 1)
        let row = try #require(self.scan.rows[item])
        #expect(row.state == .cleaning)
        #expect(row.cleaningKilobytes == 5)
        #expect(row.share?.isWhole == false)
    }

    @Test
    func `an item's end and the next one's start draw the window once`() throws {
        try #require(self.items.count > 1)
        #expect(self.scan.beginCleaning() != nil)
        self.scan.startCleaning(self.items[0])
        var draws = 0
        let view = DrawnView(RowsReaderView(scan: self.scan) { draws += 1 }, width: 40, height: 40)
        draws = 0

        self.scan.finishCleaning(self.items[0], outcome: nil)
        self.scan.startCleaning(self.items[1])
        _ = view.picture()
        #expect(draws == 1)
    }
}
