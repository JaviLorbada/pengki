import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Scan row")
struct ScanRowTests {
    private let found = ItemResult(
        item: .cargoBuilds,
        paths: ["/w/ferris/target"],
        kilobytes: 1024,
        location: "",
        folderKilobytes: ["/w/ferris/target": 1024],
        kept: [KeptFolder(path: "/w/ferris/target", repository: "/w/ferris/target/zlib", kilobytes: 1024)],
    )

    @Test
    func `a row counts the folders this scan kept, not the last scan's`() {
        #expect(ScanRow(item: .cargoBuilds, state: .measured, result: self.found).keptCount == 1)
        #expect(ScanRow(item: .cargoBuilds, state: .waiting, previous: self.found).keptCount == 0)
        #expect(ScanRow(item: .gradleBuilds, state: .measured, result: ItemResult(.gradleBuilds, kilobytes: 4))
            .keptCount == 0)
    }

    @Test
    func `a clean takes a kept folder when the row goes whole, or when it is one of the parts`() {
        let row = ScanRow(item: .cargoBuilds, state: .measured, result: self.found)
        #expect(row.cleanTakesKeptFolder([]))
        #expect(row.cleanTakesKeptFolder([.folder("/w/ferris/target")]))
        #expect(!row.cleanTakesKeptFolder([.folder("/w/other/target")]))
        #expect(!ScanRow(item: .cargoBuilds, state: .measured, result: ItemResult(.cargoBuilds, kilobytes: 4))
            .cleanTakesKeptFolder([]))
    }

    @Test
    func `a row says its cost until it has nothing to clean, by this scan or the last`() {
        let states: [ScanRow.State] = [.waiting, .measuring, .notMeasured, .measured, .cleaning, .cleaned]
        for state in states {
            #expect(ScanRow(.npmCache, state, kilobytes: 4).cleaningCost == .download)
        }
        #expect(ScanRow(.npmCache, .waiting, kilobytes: 0, previous: 4).cleaningCost == .download)
        #expect(ScanRow(.npmCache, .waiting, kilobytes: 0, previous: 0).cleaningCost == nil)
        #expect(ScanRow(.npmCache, .measured, kilobytes: 0, previous: 4).cleaningCost == nil)
    }

    @Test
    func `a row holding a kept folder counts it`() {
        let row = ScanRow(item: .swiftpmBuilds, state: .measured, result: self.found)
        #expect(row.isLive)
        #expect(row.kilobytes == 1024)
    }
}
