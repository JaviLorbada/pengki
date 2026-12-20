import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Tally")
struct TallyTests {
    @Test
    func `measured rows come first by size, then the one measuring, then the rest by the last scan`() {
        let rows = Tally(ordered: [
            ScanRow(.npmCache, .measured, kilobytes: 10),
            ScanRow(.derivedData, .waiting, kilobytes: 0, previous: 50),
            ScanRow(.homebrew, .measuring, kilobytes: 5),
            ScanRow(.swiftpmCache, .measured, kilobytes: 90),
            ScanRow(.toolCaches, .notMeasured, kilobytes: 0, previous: 70),
            ScanRow(.gradleBuilds, .measured, kilobytes: 0),
        ])
        #expect(rows.ordered.map(\.item)
            == [.swiftpmCache, .npmCache, .gradleBuilds, .homebrew, .toolCaches, .derivedData])
        #expect(rows.live.map(\.item) == [.swiftpmCache, .npmCache], "nothing to clean in an empty one")
        #expect(rows.measuredCount == 3)
        #expect(rows.notMeasuredCount == 1)
        #expect(rows.measuringItems == [.homebrew])
        #expect(rows.progress == 0.5)
    }

    @Test
    func `the total counts this scan's sizes, the running counts and the last scan's for what is waiting`() {
        let rows = Tally(ordered: [
            ScanRow(.npmCache, .measured, kilobytes: 10),
            ScanRow(.homebrew, .measuring, kilobytes: 5),
            ScanRow(.derivedData, .waiting, kilobytes: 0, previous: 50),
            ScanRow(.toolCaches, .notMeasured, kilobytes: 0, previous: 70),
        ])
        #expect(rows.reclaimableKilobytes == 65)
        #expect(rows.kilobytes(of: .xcode) == 50)
        #expect(rows.showsPrevious)
        #expect(rows.familyShowsPrevious(.xcode))
        #expect(!rows.familyShowsPrevious(.npm))
        #expect(rows.measuredKilobytes(of: .otherTools) == nil, "nothing known yet")
        #expect(rows.markedKilobytes([.npmCache, .homebrew]) == 10, "only what can be cleaned")
    }

    @Test
    func `the totals keep what a clean is taking until it is gone, and leave out what it took`() {
        let rows = Tally(ordered: [
            ScanRow(.derivedData, .cleaning, kilobytes: 100),
            ScanRow(.npmCache, .cleaned, kilobytes: 40),
            ScanRow(.homebrew, .measured, kilobytes: 5),
        ])
        #expect(rows.reclaimableKilobytes == 105)
        #expect(rows.kilobytes(of: .xcode) == 100)
    }

    @Test
    func `a waiting row with no last scan weighs the average so far, and an unmeasured one nothing`() {
        let rows = Tally(ordered: [
            ScanRow(.npmCache, .measured, kilobytes: 10),
            ScanRow(.swiftpmCache, .measured, kilobytes: 30),
            ScanRow(.derivedData, .waiting, kilobytes: 0),
            ScanRow(.homebrew, .waiting, kilobytes: 0, previous: 0),
            ScanRow(.toolCaches, .notMeasured, kilobytes: 0, previous: 70),
        ])
        #expect(rows.chartWeight(rows.rows[2]) == 20)
        #expect(rows.chartWeight(rows.rows[3]) == 1, "never nothing, so the segment shows")
        #expect(rows.chartWeight(rows.rows[4]) == 0)
        let waiting = ScanRow(.derivedData, .waiting, kilobytes: 0)
        #expect(Tally(ordered: [waiting]).chartWeight(waiting) == 1)
    }

    @Test
    func `a clean keeps what it took in the ring until it ends, then the ring closes up`() {
        let taken = ScanRow(.npmCache, .cleaned, kilobytes: 40, takenWhole: true)
        let earlier = ScanRow(.homebrew, .cleaned, kilobytes: 30)
        let rows = [ScanRow(.derivedData, .measured, kilobytes: 10), taken, earlier]
        let cleaning = Tally(ordered: rows, isCleaning: true)
        #expect(cleaning.chartWeight(taken) == 40)
        #expect(cleaning.chartWeight(earlier) == 0, "closed up after an earlier clean")
        let done = Tally(ordered: rows)
        #expect(done.chartWeight(taken) == 0)
        #expect(done.chartWeight(taken, keepingCleaned: true) == 40, "while it still fades")
    }

    @Test
    func `the ring eats what a clean takes where it was, and leaves an item it couldn't take whole`() {
        let rows = [
            ScanRow(.derivedData, .cleaning, kilobytes: 100, takenWhole: true),
            ScanRow(.npmCache, .cleaned, kilobytes: 40, takenWhole: true),
            ScanRow(.homebrew, .measured, kilobytes: 30, takenWhole: true),
            ScanRow(.swiftpmCache, .measured, kilobytes: 20),
        ]
        let cleaning = Tally(ordered: rows, isCleaning: true).ringBites
        let eaten = Dictionary(uniqueKeysWithValues: cleaning.map { ($0.item, $0.eaten) })
        #expect(eaten == [.derivedData: 0, .npmCache: 2], "how far it has got comes apart")
        #expect(cleaning.allSatisfy { $0.end > $0.start })
        let done = Tally(ordered: Array(rows.dropFirst())).ringBites
        let during = Tally(ordered: Array(rows.dropFirst()), isCleaning: true).ringBites
        #expect(done.map(\.item) == [.npmCache], "drawn by the chart again")
        #expect(done.map(\.start) == during.filter { $0.item == .npmCache }.map(\.start))
    }

    @Test
    func `the sidebar's sizes are the listings' sums, worktrees only those with nothing to lose`() {
        #expect(sampleExtras.xcodesKilobytes == 12_582_912 + 11_534_336)
        #expect(sampleExtras.runtimesKilobytes == 7_689_179 + 8_295_197 + 4_089_446)
        #expect(sampleExtras.removableWorktreesKilobytes == 2 * 623_000)
        #expect(sampleExtras.simulatorsKilobytes == 26_537_136 + 8192)
        #expect(sampleAndroid.studiosKilobytes == 3_500_000)
        #expect(sampleAndroid.sdkKilobytes == 9_000_000 + 120_000 + 150_000 + 900_000 + 6_000_000)
        #expect(sampleAndroid.gradleCachesKilobytes == 4_000_000)
    }
}
