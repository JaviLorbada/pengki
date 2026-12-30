import Testing
@testable import PengkiApp
@testable import PengkiKit

@Suite("Spoken row")
struct SpokenRowTests {
    private let size = SizeText.of(kilobytes: 2048)

    @Test
    func `it names the item and its family, then its size and whether it is marked`() {
        let row = ScanRow(.npmCache, .measured, kilobytes: 2048)
        #expect(SpokenRow(row, marked: false, warning: nil).label == "npm cache, npm")
        #expect(SpokenRow(row, marked: false, warning: nil).value == "\(self.size), not marked")
        #expect(SpokenRow(row, marked: true, warning: nil).value == "\(self.size), marked")
        #expect(SpokenRow(row, marked: true, warning: nil, lastUse: "changed yesterday").value ==
            "\(self.size), changed yesterday, marked")
    }

    @Test
    func `it says what is happening to a row with no size yet, and nothing of marks`() {
        let spoken = { (row: ScanRow) in
            SpokenRow(row, marked: false, warning: nil).value
        }
        #expect(spoken(ScanRow(.npmCache, .waiting, kilobytes: 0)) == "waiting")
        #expect(spoken(ScanRow(.npmCache, .waiting, kilobytes: 0, previous: 2048)) ==
            "\(self.size), from the last scan")
        #expect(spoken(ScanRow(.npmCache, .measuring, kilobytes: 0)) == "measuring")
        #expect(spoken(ScanRow(.npmCache, .measuring, kilobytes: 2048)) == "measuring, \(self.size) so far")
        #expect(spoken(ScanRow(.npmCache, .notMeasured, kilobytes: 0)) == "not measured")
        #expect(spoken(ScanRow(.npmCache, .measured, kilobytes: 0)) == "nothing to clean")
    }

    @Test
    func `it says what a clean left, and where it went`() {
        var row = ScanRow(.npmCache, .cleaning, kilobytes: 2048)
        #expect(SpokenRow(row, marked: true, warning: nil).value == "cleaning, \(self.size) left")
        let halfGone = SpokenRow(row, removedBytes: 1024 * 1024, marked: true, warning: nil)
        #expect(halfGone.value == "cleaning, \(SizeText.of(kilobytes: 1024)) left")
        row.state = .cleaned
        var outcome = CleanOutcome(item: .npmCache, mode: .trash)
        outcome.removed = [CleanOutcome.Removed(original: "/npm", trashed: "/Trash/npm")]
        row.outcome = outcome
        #expect(SpokenRow(row, marked: false, warning: nil).value == "\(self.size), in the Trash")
        row.outcome = CleanOutcome(item: .npmCache, mode: .delete)
        #expect(SpokenRow(row, marked: false, warning: nil).value == "\(self.size), deleted")
    }

    @Test
    func `it says when an earlier clean is still to put back`() {
        let spoken = { (kilobytes: Int64) in
            SpokenRow(
                ScanRow(.npmCache, .measured, kilobytes: kilobytes),
                marked: false,
                warning: nil,
                hasEarlierClean: true,
            )
        }
        #expect(spoken(0).value == "nothing to clean, some to put back")
        #expect(spoken(2048).value == "\(self.size), some to put back, not marked")
    }

    @Test
    func `it ends with a kept folder's warning`() {
        let row = ScanRow(.cargoBuilds, .measured, kilobytes: 2048)
        let warning = "ferris/target has a git repository. Check it before you clean."
        #expect(SpokenRow(row, marked: false, warning: warning).value == "\(self.size), not marked. \(warning)")
    }
}
