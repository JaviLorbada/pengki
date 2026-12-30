import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Menu bar panel's caches")
struct PanelCachesTests {
    private func rows(_ rows: [ScanRow]) -> [PanelCache] {
        PanelCaches(Tally(ordered: rows)).rows
    }

    @Test
    func `simulators without a runtime have a row under Xcode, and the rows add up to what is reclaimable`() {
        let tally = Tally(measured: [
            ItemResult(.derivedData, kilobytes: 8000),
            ItemResult(.simulators, kilobytes: 5000),
            ItemResult(.homebrew, kilobytes: 9000),
        ])
        let rows = PanelCaches(tally).rows
        #expect(rows.map(\.entry) == [
            .cache(.xcode),
            .apart(.simulators),
            .cache(.swiftPackages),
            .cache(.homebrew),
            .cache(.npm),
            .cache(.otherTools),
        ])
        #expect(rows.map(\.kilobytes) == [8000, 5000, nil, 9000, nil, nil])
        #expect(rows.compactMap(\.kilobytes).reduce(0, +) == tally.reclaimableKilobytes)
        #expect(rows[1].entry.name == "Simulators")
        #expect(rows[1].entry.detail == "without a runtime")
        #expect(rows.count(where: { $0.entry.detail != nil }) == 1)
    }

    @Test
    func `the row of its own is there only while there is something of it`() {
        let isListed = { (simulators: ScanRow) in
            self.rows([ScanRow(.derivedData, .measured, kilobytes: 8000), simulators])
                .contains { $0.entry == .apart(.simulators) }
        }
        #expect(isListed(ScanRow(.simulators, .waiting, kilobytes: 0, previous: 5000)), "as the last scan had it")
        #expect(isListed(ScanRow(.simulators, .cleaning, kilobytes: 5000)))
        #expect(isListed(ScanRow(.simulators, .notMeasured, kilobytes: 0, previous: 5000)), "a scan stopped before it")
        #expect(!isListed(ScanRow(.simulators, .waiting, kilobytes: 0)))
        #expect(!isListed(ScanRow(.simulators, .measured, kilobytes: 0)))
        #expect(!isListed(ScanRow(.simulators, .cleaned, kilobytes: 5000)))
    }

    @Test(arguments: [(5000, 6000), (5000, 0), (0, 5000), (0, 0)] as [(Int64, Int64)])
    func `no row comes, goes or moves while a scan runs, and each keeps its last size until the new one is in`(
        before: Int64,
        after: Int64,
    ) {
        let items: [(item: Item, before: Int64, after: Int64)] = [
            (.derivedData, 8000, 9000), (.simulators, before, after), (.npmCache, 1000, 0),
        ]
        let last = self.rows(items.map { ScanRow($0.item, .measured, kilobytes: $0.before) })
        for step in 0..<items.count * 3 {
            // One item after another: it waits, starts, counts and is measured.
            let scan = items.enumerated().map { index, row in
                let at = min(max(step - index * 3, 0), 3)
                let state: ScanRow.State = [.waiting, .measuring, .measuring, .measured][at]
                return ScanRow(row.item, state, kilobytes: [0, 0, 10, row.after][at], previous: row.before)
            }
            let measured = scan.filter(\.wasMeasured).map(\.item)
            let caches = PanelCaches(Tally(ordered: scan))
            #expect(caches.rows.map(\.entry) == last.map(\.entry))
            #expect(zip(caches.rows, last).allSatisfy { row, last in
                row.kilobytes == last.kilobytes || !Set(measured).isDisjoint(with: row.entry.items)
            })
            #expect(caches.rows.compactMap(\.kilobytes).reduce(0, +) == caches.reclaimableKilobytes)
        }
        let ended = self.rows(items.map { ScanRow($0.item, .measured, kilobytes: $0.after, previous: $0.before) })
        #expect(ended.contains { $0.entry == .apart(.simulators) } == (after > 0))
    }

    @Test
    func `a cache says it was cleaned once nothing else is left of it, though its simulators are`() {
        let rows = self.rows([
            ScanRow(.derivedData, .cleaned, kilobytes: 8000),
            ScanRow(.compilationCache, .measured, kilobytes: 0),
            ScanRow(.simulators, .measured, kilobytes: 5000),
            ScanRow(.homebrew, .cleaned, kilobytes: 900),
            ScanRow(.npmCache, .cleaned, kilobytes: 1000),
            ScanRow(.nodeModules, .cleaning, kilobytes: 500),
            ScanRow(.toolCaches, .cleaned, kilobytes: 200),
            ScanRow(.gradleBuilds, .measured, kilobytes: 100),
        ])
        #expect(rows.map(\.state) == [.cleaned, .opens, .opens, .cleaned, .opens, .opens])
        #expect(rows[1].kilobytes == 5000)
    }

    @Test
    func `a size that couldn't be told isn't 0`() {
        var homebrew = ScanRow(.homebrew, .measured, kilobytes: 0)
        homebrew.result?.sizeKnown = false
        let rows = self.rows([homebrew, ScanRow(.npmCache, .measured, kilobytes: 0)])
        #expect(rows.first { $0.entry == .cache(.homebrew) }?.kilobytes == nil)
        #expect(rows.first { $0.entry == .cache(.npm) }?.kilobytes == 0)

        homebrew = ScanRow(item: .homebrew, state: .waiting, previous: homebrew.result)
        #expect(
            self.rows([homebrew]).first { $0.entry == .cache(.homebrew) }?.kilobytes == nil,
            "nor as the last scan had it",
        )
    }

    @Test
    func `a cache with a size that couldn't be told doesn't say it was cleaned`() {
        var folders = ScanRow(.nodeModules, .measured, kilobytes: 0)
        let npm = {
            self.rows([ScanRow(.npmCache, .cleaned, kilobytes: 1000), folders]).first { $0.entry == .cache(.npm) }
        }
        #expect(npm()?.state == .cleaned)
        folders.result?.sizeKnown = false
        #expect(npm()?.state != .cleaned)
        #expect(npm()?.kilobytes == nil)
    }
}
