import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@Suite("A row's folders that just changed")
struct ScanRowRecentTests {
    private let builds = RecentBuilds()

    private func lastUse(_ row: ScanRow) -> LastUse {
        LastUse(row: row, running: [], now: self.builds.now, unusedAfter: 30)
    }

    @Test
    func `a row with only those isn't live, but says when and how much, and has parts to clean`() {
        let row = self.builds.row(settled: 0)
        #expect(!row.isLive)
        #expect(row.hasPartsToClean)
        #expect(row.showsParts)
        #expect(row.uncountedNote == "\(SizeText.of(kilobytes: 1024)) not counted yet")
        #expect(self.lastUse(row).text == "changed \(self.builds.ago)")
        #expect(self.lastUse(row).recency == .justChanged)
        #expect(self.lastUse(row).lastTouched == self.builds.lastChange)
        #expect(SpokenRow(row, marked: false, warning: nil, lastUse: self.lastUse(row).text).value
            == "nothing to clean yet, changed \(self.builds.ago), \(SizeText.of(kilobytes: 1024)) not counted yet")
    }

    @Test
    func `beside one that counts, the row speaks of what its Clean takes, and says what it doesn't`() {
        let row = self.builds.row()
        let note = "\(SizeText.of(kilobytes: 1024)) more not counted yet"
        #expect(row.isLive)
        #expect(row.kilobytes == 3072)
        #expect(row.uncountedNote == note)
        #expect(SpokenRow(row, marked: true, warning: nil, lastUse: nil).value
            == "\(SizeText.of(kilobytes: 3072)), \(note), marked")
        let threeDaysAgo = StatusText.relative(self.builds.now - 3 * 24 * 3600, to: self.builds.now)
        #expect(self.lastUse(row).recency == .recent)
        #expect(self.lastUse(row).text == "used \(threeDaysAgo)")
    }

    @Test
    func `each folder says when it changed, however old the scan`() {
        func lastUse(days: Double) -> LastUse {
            LastUse(
                part: .folder(self.builds.recent),
                of: self.builds.result(),
                running: [.xcode],
                now: self.builds.now + days * 24 * 3600,
                unusedAfter: 30,
            )
        }
        #expect(lastUse(days: 0).text == "changed \(self.builds.ago)")
        #expect(lastUse(days: 0).recency == .justChanged)
        #expect(lastUse(days: 40).text?.hasPrefix("changed ") == true, "never unused")
    }

    @Test
    func `while one is deleted, the row's size stays, as it was never in it`() {
        let row = self.builds.row().startingClean(of: 0, uncounted: 1024)
        #expect(row.losesNothingMeasured)
        #expect(row.leftKilobytes(removedBytes: 0) == 3072)
        #expect(row.cleaningProgress(removedInAll: 512 * 1024) == 0.5)
    }

    @Test
    func `with one that counts, how far it got is of both, whichever goes first`() {
        let row = self.builds.row().startingClean(of: 3072, uncounted: 1024)
        #expect(row.cleaningProgress(removedInAll: 1024 * 1024) == 0.25)
        #expect(row.cleaningProgress(removedBytes: 0) == nil, "the ring hasn't lost any of it")
        #expect(row.cleaningProgress(removedInAll: 4096 * 1024) == 1)
    }

    @Test
    func `once cleaned or being cleaned, nothing of it is left to tell`() {
        var row = self.builds.row(settled: 0)
        row.state = .cleaning
        #expect(row.uncountedKilobytes == 0)
        #expect(row.uncountedNote == nil)
        #expect(!row.hasPartsToClean)
    }
}
