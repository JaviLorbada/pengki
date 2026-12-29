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
    func `folders that just changed count in no total, and put their row before the empty ones`() {
        let rows = Tally(ordered: [
            ScanRow(.gradleBuilds, .measured, kilobytes: 0),
            RecentBuilds().row(settled: 0),
            ScanRow(.npmCache, .measured, kilobytes: 10),
        ])
        #expect(rows.ordered.map(\.item) == [.npmCache, .swiftpmBuilds, .gradleBuilds])
        #expect(rows.reclaimableKilobytes == 10)
        #expect(rows.kilobytes(of: Item.swiftpmBuilds.family) == 0)
        #expect(rows.live.map(\.item) == [.npmCache])
        #expect(rows.chartWeight(rows.rows[1]) == 0)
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
        #expect(rows.marked([.npmCache, .homebrew]).map(\.item) == [.npmCache], "only what can be cleaned")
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
            ScanRow(.homebrew, .measured, kilobytes: 30),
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
    func `a clean of parts eats their share of the segment, and the rest stays`() throws {
        let row = ScanRow(.derivedData, .measured, kilobytes: 100)
        let other = ScanRow(.npmCache, .measured, kilobytes: 100)
        let going = row.startingClean(of: 25)
        let during = try #require(Tally(ordered: [going, other], isCleaning: true).ringBites.first)
        #expect(during.isPart)
        #expect(during.eaten == 0)
        #expect(abs(during.end - 0.125) < 0.001, "a quarter of its half of the ring")

        // Only some of them could go: the bites take what went, in the place it had.
        let done = going.finishingParts(left: ItemResult(.derivedData, kilobytes: 80), took: 20)
        let cleaning = Tally(ordered: [done, other], isCleaning: true)
        #expect(cleaning.chartWeight(done) == 100, "its place is kept until the clean ends")
        let over = Tally(ordered: [done, other])
        #expect(over.chartWeight(done) == 80)
        for tally in [cleaning, over] {
            let bite = try #require(tally.ringBites.first)
            #expect(bite.eaten == 2)
            #expect(abs(bite.end - 0.1) < 0.001)
        }
    }

    @Test
    func `the chart leaves room for the bites of a clean of parts until it ends`() throws {
        let row = ScanRow(.derivedData, .measured, kilobytes: 100)
        let going = row.startingClean(of: 25)
        let done = going.finishingParts(left: ItemResult(.derivedData, kilobytes: 80), took: 20)
        let failed = going.finishingParts(left: ItemResult(.derivedData, kilobytes: 100), took: 0)
        let whole = row.startingClean(of: nil)
        let cleaning = Tally(ordered: [going], isCleaning: true)
        #expect(cleaning.eatenWeight(of: going, in: 0.5) == 0.125)
        #expect(try abs(#require(cleaning.eatenWeight(of: done, in: 0.5)) - 0.1) < 0.001, "as much as went")
        #expect(cleaning.eatenWeight(of: failed, in: 0.5) == nil)
        #expect(cleaning.eatenWeight(of: whole, in: 0.5) == nil, "the bites draw all of it")
        #expect(cleaning.eatenWeight(of: row, in: 0.5) == nil)
        #expect(Tally(ordered: [done]).eatenWeight(of: done, in: 0.5) == 0, "the ring closes up")
    }

    @Test
    func `an item left empty by a clean of all its parts is eaten whole, though one was already gone`() throws {
        let going = ScanRow(.derivedData, .measured, kilobytes: 100).startingClean(of: 100)
        let done = going.finishingParts(left: ItemResult(.derivedData, kilobytes: 0), took: 60)
        let bite = try #require(Tally(ordered: [done], isCleaning: true).ringBites.first)
        #expect(!bite.isPart)
        #expect(bite.end == 1)
    }

    @Test
    func `parts that couldn't go, or were already gone, take no bite`() {
        let going = ScanRow(.derivedData, .measured, kilobytes: 100).startingClean(of: 25)
        let failed = going.finishingParts(left: ItemResult(.derivedData, kilobytes: 100), took: 0)
        let gone = going.finishingParts(left: ItemResult(.derivedData, kilobytes: 75), took: 0)
        #expect(Tally(ordered: [failed], isCleaning: true).ringBites.isEmpty)
        #expect(Tally(ordered: [gone], isCleaning: true).ringBites.isEmpty)
        #expect(Tally(ordered: [gone]).chartWeight(gone) == 75)
    }

    @Test(arguments: [Int64(100), 0])
    func `folders the scan didn't measure take no bite, whatever the item's size`(kilobytes: Int64) {
        let row = ScanRow(.derivedData, .measured, kilobytes: kilobytes)
        let other = ScanRow(.npmCache, .measured, kilobytes: 100)
        let going = row.startingClean(of: 0)
        let done = going.finishingParts(left: ItemResult(.derivedData, kilobytes: kilobytes), took: 0)
        for row in [going, done] {
            let tally = Tally(ordered: [row, other], isCleaning: true)
            #expect(tally.ringBites.isEmpty)
            #expect(tally.eatenWeight(of: row, in: 0.5) == nil)
            #expect(tally.chartWeight(row) == Double(kilobytes), "the segment stays as it is")
        }
    }

    @Test
    func `what ticked parts lost stays eaten while folders the scan didn't measure go after them`() throws {
        let other = ScanRow(.npmCache, .measured, kilobytes: 100)
        let left = ItemResult(.derivedData, kilobytes: 75)
        let parts = ScanRow(.derivedData, .measured, kilobytes: 100)
            .startingClean(of: 25)
            .finishingParts(left: left, took: 25)
        let before = try #require(Tally(ordered: [parts, other], isCleaning: true).ringBites.first)
        let going = parts.startingClean(of: 0)
        for row in [going, going.finishingParts(left: left, took: 0)] {
            let tally = Tally(ordered: [row, other], isCleaning: true)
            #expect(tally.ringBites.map(\.eaten) == [2])
            #expect(tally.ringBites.first?.end == before.end)
            #expect(tally.chartWeight(row) == 100, "its place is kept until the clean ends")
        }
    }

    @Test
    func `the sidebar's sizes are the listings' sums, with every worktree, since any can go`() {
        #expect(sampleExtras.xcodesKilobytes == 12_582_912 + 11_534_336)
        #expect(sampleExtras.runtimesKilobytes == 7_689_179 + 8_295_197 + 4_089_446)
        #expect(sampleExtras.worktreesKilobytes == 5 * 623_000)
        #expect(sampleExtras.simulatorsKilobytes == 26_537_136 + 8192)
        #expect(sampleAndroid.studiosKilobytes == 3_500_000)
        #expect(sampleAndroid.sdkKilobytes == 9_000_000 + 120_000 + 150_000 + 900_000 + 6_000_000)
        #expect(sampleAndroid.gradleCachesKilobytes == 4_000_000)
    }
}
