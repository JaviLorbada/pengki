import CoreGraphics
import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Tally: the blocks")
struct TallyBlocksTests {
    private let size = CGSize(width: 500, height: 240)
    private let simulators = ScanRow(.simulators, .measured, kilobytes: 60)
    private let derivedData = ScanRow(.derivedData, .measured, kilobytes: 100)

    @Test
    func `the blocks keep their places until the clean ends, whole or in part`() {
        let before = Tally(ordered: [self.derivedData, self.simulators]).blockCells(in: self.size)
        let left = ItemResult(.derivedData, kilobytes: 20)
        let rows = [
            self.derivedData.startingClean(of: nil),
            ScanRow(.derivedData, .cleaned, kilobytes: 100, takenWhole: true),
            // Smaller than the other now, and still where it was.
            self.derivedData.startingClean(of: 80).finishingParts(left: left, took: 80),
        ]
        for row in rows {
            let during = Tally(ordered: [row, self.simulators], isCleaning: true)
            #expect(during.blockCells(in: self.size) == before)
            let after = Tally(ordered: [row, self.simulators])
            #expect(after.blockCells(in: self.size, keepingCleaned: true) == before)
        }
    }

    @Test
    func `blocks of the same size keep their places as one of them loses a part`() {
        let same = ScanRow(.simulators, .measured, kilobytes: 100)
        let before = Tally(ordered: [self.derivedData, same]).blockCells(in: self.size)
        let part = self.derivedData
            .startingClean(of: 50)
            .finishingParts(left: ItemResult(.derivedData, kilobytes: 50), took: 50)
        let during = Tally(ordered: [part, same], isCleaning: true)
        #expect(during.blockCells(in: self.size) == before)
        let after = Tally(ordered: [part, same])
        #expect(after.blockCells(in: self.size, keepingCleaned: true) == before)
    }

    @Test
    func `once the clean ends, what it took has no block`() {
        let cleaned = ScanRow(.derivedData, .cleaned, kilobytes: 100, takenWhole: true)
        let after = Tally(ordered: [cleaned, self.simulators]).blockCells(in: self.size)
        #expect(after.map(\.id) == [.simulators])
    }

    @Test
    func `a clean bites as much of a block as it takes, and none when nothing went`() {
        let left = ItemResult(.derivedData, kilobytes: 75)
        let part = self.derivedData.startingClean(of: 50).finishingParts(left: left, took: 25)
        let failed = self.simulators
            .startingClean(of: 30)
            .finishingParts(left: ItemResult(.simulators, kilobytes: 60), took: 0)
        let bites = Tally(ordered: [part, failed]).blockBites
        #expect(bites.map(\.item) == [.derivedData])
        #expect(bites.map(\.portion) == [0.25])
        #expect(bites.map(\.eaten) == [2])
    }

    @Test
    func `folders the scan didn't measure take no bite of a block, and leave the ones before them`() {
        let before = Tally(ordered: [self.derivedData, self.simulators]).blockCells(in: self.size)
        let going = self.derivedData.startingClean(of: 0)
        let alone = Tally(ordered: [going, self.simulators], isCleaning: true)
        #expect(alone.blockBites.isEmpty)
        #expect(alone.blockCells(in: self.size) == before)

        let parts = self.derivedData
            .startingClean(of: 25)
            .finishingParts(left: ItemResult(.derivedData, kilobytes: 75), took: 25)
        let after = Tally(ordered: [parts.startingClean(of: 0), self.simulators], isCleaning: true)
        #expect(after.blockBites.map(\.portion) == [0.25])
        #expect(after.blockBites.map(\.eaten) == [2])
        #expect(after.blockCells(in: self.size) == before)
    }
}
