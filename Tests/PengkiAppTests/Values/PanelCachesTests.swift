import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Menu bar panel's caches")
struct PanelCachesTests {
    private func rows(_ rows: [ScanRow]) -> [PanelCache] {
        PanelCaches(Tally(ordered: rows)).rows
    }

    @Test
    func `the rows add up to what is reclaimable`() {
        let tally = Tally(measured: [
            ItemResult(.derivedData, kilobytes: 8000),
            ItemResult(.simulators, kilobytes: 5000),
            ItemResult(.homebrew, kilobytes: 9000),
        ])
        let rows = PanelCaches(tally).rows
        #expect(rows.map(\.family) == Family.allCases)
        #expect(rows.map(\.kilobytes) == [13000, nil, 9000, nil, nil])
        #expect(rows.compactMap(\.kilobytes).reduce(0, +) == tally.reclaimableKilobytes)
    }

    @Test
    func `a size that couldn't be told isn't 0`() {
        var homebrew = ScanRow(.homebrew, .measured, kilobytes: 0)
        homebrew.result?.sizeKnown = false
        let rows = self.rows([homebrew, ScanRow(.npmCache, .measured, kilobytes: 0)])
        #expect(rows.first { $0.family == .homebrew }?.kilobytes == nil)
        #expect(rows.first { $0.family == .npm }?.kilobytes == 0)

        homebrew = ScanRow(item: .homebrew, state: .waiting, previous: homebrew.result)
        #expect(self.rows([homebrew]).first { $0.family == .homebrew }?.kilobytes == nil, "nor as the last scan had it")
    }
}
