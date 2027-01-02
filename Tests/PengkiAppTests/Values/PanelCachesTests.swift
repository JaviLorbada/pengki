import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Menu bar panel's caches")
struct PanelCachesTests {
    private let tally = Tally(measured: [
        ItemResult(.derivedData, kilobytes: 8000),
        ItemResult(.simulators, kilobytes: 5000),
        ItemResult(.swiftpmCache, kilobytes: 3000),
        ItemResult(.homebrew, kilobytes: 9000),
        ItemResult(.npmCache, kilobytes: 1000),
        ItemResult(.toolCaches, kilobytes: 2000),
    ])

    private func rows(_ rows: [ScanRow]) -> [PanelCache] {
        PanelCaches(Tally(ordered: rows), chosen: []).rows
    }

    @Test
    func `while no one has chosen, the three biggest that the Trash can give back are ticked`() {
        let caches = PanelCaches(self.tally, chosen: nil)
        #expect(caches.ticked == [.xcode, .swiftPackages, .otherTools])
        #expect(caches.rows.map(\.state) == [
            .box(isOn: true),
            .box(isOn: true),
            .box(isOn: false),
            .box(isOn: true),
        ])
    }

    @Test(arguments: [nil, [.xcode, .homebrew, .npm], [], Set(Family.allCases)])
    func `what the ticks take is what the ticked rows add up to, and nothing its own tool deletes`(
        chosen: Set<Family>?,
    ) {
        let caches = PanelCaches(self.tally, chosen: chosen)
        #expect(caches.kilobytes == caches.rows
            .filter { $0.state == .box(isOn: true) }
            .compactMap(\.kilobytes)
            .reduce(0, +))
        #expect(caches.items.allSatisfy { !$0.cleanedByItsTool })
        #expect(caches.items.isEmpty == (chosen == []))
    }

    @Test
    func `what its own tool deletes has no row, and no part of the ring or its total`() {
        let caches = PanelCaches(self.tally, chosen: nil)
        #expect(caches.rows.map(\.family) == [.xcode, .swiftPackages, .npm, .otherTools])
        #expect(caches.rows.map(\.kilobytes) == [8000, 3000, 1000, 2000])
        #expect(caches.slices().map(\.family) == caches.rows.map(\.family))
        #expect(caches.reclaimableKilobytes == 14000)
    }

    @Test
    func `a tick comes off and on`() {
        let first = PanelCaches(self.tally, chosen: [.npm])
        #expect(first.toggling(.xcode) == [.npm, .xcode])
        #expect(first.toggling(.npm) == [])
    }

    @Test
    func `the last scan's sizes tick the biggest, though there is nothing to take until this one's`() {
        let tally = Tally(ordered: [
            ScanRow(.derivedData, .waiting, kilobytes: 0, previous: 8000),
            ScanRow(.npmCache, .measured, kilobytes: 0),
        ])
        #expect(PanelCaches(tally, chosen: nil).ticked == [.xcode])
        #expect(PanelCaches(tally, chosen: nil).items.isEmpty)
        #expect(PanelCaches(Tally(ordered: []), chosen: nil).ticked.isEmpty, "before the first scan")
        let first = [ScanRow(.npmCache, .measured, kilobytes: 1000), ScanRow(.toolCaches, .measuring, kilobytes: 0)]
        #expect(PanelCaches(Tally(ordered: first), chosen: nil).ticked.isEmpty, "until the first scan ends")
    }

    @Test(arguments: [(5000, 6000), (5000, 0), (0, 5000), (0, 0)] as [(Int64, Int64)])
    func `no row comes, goes or moves while a scan runs, and each keeps its last size until the new one is in`(
        before: Int64,
        after: Int64,
    ) {
        let items: [(item: Item, before: Int64, after: Int64)] = [
            (.derivedData, 8000, 9000), (.swiftpmCache, before, after), (.npmCache, 1000, 0),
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
            let caches = PanelCaches(Tally(ordered: scan), chosen: [])
            #expect(caches.rows.map(\.family) == last.map(\.family))
            #expect(zip(caches.rows, last).allSatisfy { row, last in
                row.kilobytes == last.kilobytes || !Set(measured).isDisjoint(with: row.family.items)
            })
            #expect(caches.rows.compactMap(\.kilobytes).reduce(0, +) == caches.reclaimableKilobytes)
            let pieces = caches.slices()
            #expect(pieces.map(\.family) == last.map(\.family), "the ring's keep their order too")
            #expect(pieces.first { $0.family == .xcode }.map { $0.share > 0 } == true, "and never drop to 0")
        }
    }

    @Test
    func `a cache says it was cleaned once nothing else is left of it, though the window has its simulators`() {
        let rows = self.rows([
            ScanRow(.derivedData, .cleaned, kilobytes: 8000),
            ScanRow(.compilationCache, .measured, kilobytes: 0),
            ScanRow(.simulators, .measured, kilobytes: 5000),
            ScanRow(.npmCache, .cleaned, kilobytes: 1000),
            ScanRow(.nodeModules, .cleaning, kilobytes: 500),
            ScanRow(.toolCaches, .cleaned, kilobytes: 200),
            ScanRow(.gradleBuilds, .measured, kilobytes: 100),
        ])
        #expect(rows.map(\.state) == [
            .cleaned,
            .box(isOn: false),
            .box(isOn: false),
            .box(isOn: false),
        ])
    }

    @Test
    func `a size that couldn't be told isn't 0`() {
        var tools = ScanRow(.toolCaches, .measured, kilobytes: 0)
        tools.result?.sizeKnown = false
        let rows = self.rows([tools, ScanRow(.npmCache, .measured, kilobytes: 0)])
        #expect(rows.first { $0.family == .otherTools }?.kilobytes == nil)
        #expect(rows.first { $0.family == .npm }?.kilobytes == 0)

        tools = ScanRow(item: .toolCaches, state: .waiting, previous: tools.result)
        #expect(
            self.rows([tools]).first { $0.family == .otherTools }?.kilobytes == nil,
            "nor as the last scan had it",
        )
    }

    @Test
    func `a cache with a size that couldn't be told doesn't say it was cleaned`() {
        var folders = ScanRow(.nodeModules, .measured, kilobytes: 0)
        let npm = {
            self.rows([ScanRow(.npmCache, .cleaned, kilobytes: 1000), folders]).first { $0.family == .npm }
        }
        #expect(npm()?.state == .cleaned)
        folders.result?.sizeKnown = false
        #expect(npm()?.state != .cleaned)
        #expect(npm()?.kilobytes == nil)
    }

    @Test
    func `Clean asks first about a folder that holds a git repository, and what Xcode may be using`() {
        let folder = "/code/Ledger/.build"
        let tally = Tally(measured: [
            ItemResult(.derivedData, kilobytes: 8000),
            ItemResult(
                item: .swiftpmBuilds,
                paths: [folder],
                kilobytes: 3000,
                location: "",
                kept: [KeptFolder(path: folder, repository: "\(folder)/Tool", kilobytes: 3000)],
            ),
            ItemResult(.npmCache, kilobytes: 1000),
        ])
        #expect(PanelCaches(tally, chosen: [.xcode, .npm]).question(running: []) == nil)
        #expect(PanelCaches(tally, chosen: [.npm]).question(running: [.xcode]) == nil)
        #expect(PanelCaches(tally, chosen: [.xcode]).question(running: [.simulator]) == .appsOpen([.simulator]))
        #expect(PanelCaches(tally, chosen: [.swiftPackages]).question(running: []) == .keptFolder)
        #expect(PanelQuestion.appsOpen([.xcode, .simulator]).line
            == "Xcode and Simulator are open, so Clean asks first.")
        #expect(PanelQuestion.keptFolder.line == "A folder holds a git repository, so Clean asks first.")
    }

    @Test
    func `the ring has a piece per row, at 0 with nothing left, and the ticked ones stand out`() {
        let slices = PanelCaches(
            Tally(ordered: [
                ScanRow(.derivedData, .measured, kilobytes: 8000),
                ScanRow(.swiftpmCache, .cleaned, kilobytes: 3000),
                ScanRow(.npmCache, .waiting, kilobytes: 0, previous: 1000),
            ]),
            chosen: [.xcode, .swiftPackages, .npm],
        ).slices()
        #expect(slices.map(\.tone) == [.ticked, .ticked, .lastScan, .unticked])
        #expect(slices.map { $0.share > 0 } == [true, false, true, false])
        #expect(abs(slices.reduce(0) { $0 + $1.share } - 1) < 0.001)
    }

    @Test
    func `a bigger cache never gets a smaller piece of the ring, however many small items the other has`() {
        // In 64 MB blocks, but npm: 2.4 GB in one item, and Other tools' 1.6 GB in four.
        let small: [(item: Item, blocks: Int64)] = [
            (.deviceSupport, 13), (.cargoBuilds, 7), (.cocoapodsPods, 4), (.toolCaches, 9), (.gradleBuilds, 4),
        ]
        let large: [(item: Item, blocks: Int64)] = [
            (.compilationCache, 113), (.derivedData, 58), (.xcodeBuilds, 7), (.deviceInstalls, 7),
            (.sourcePackages, 42), (.swiftpmCache, 24), (.swiftpmBuilds, 12),
        ]
        let npm = ItemResult(.npmCache, kilobytes: 2_343_750)
        for items in [small + large, small] {
            let tally = Tally(measured: [npm] + items.map { ItemResult($0.item, kilobytes: $0.blocks * 65536) })
            let slices = PanelCaches(tally, chosen: nil).slices()
            let largestFirst = slices
                .sorted { tally.kilobytes(of: $0.family) > tally.kilobytes(of: $1.family) }
            #expect(largestFirst.map(\.family) == slices.sorted { $0.share > $1.share }.map(\.family))
            #expect(abs(slices.reduce(0) { $0 + $1.share } - 1) < 0.001, "they fill the ring")
        }
    }

    @Test
    func `a tiny cache is still seen in the ring, whose pieces go round as the window's do`() {
        let slices = PanelCaches(
            Tally(measured: [ItemResult(.derivedData, kilobytes: 190_000_000), ItemResult(.npmCache, kilobytes: 9)]),
            chosen: nil,
        ).slices()
        #expect(slices.first { $0.family == .npm }?.share == ChartScale.minimumShare)
        #expect(slices.map(\.family) == [.xcode, .swiftPackages, .npm, .otherTools])
    }

    @Test
    func `there is nothing to clean once all of it was measured and none is left`() {
        let hasNothing = { (rows: [ScanRow]) in
            PanelCaches(Tally(ordered: rows), chosen: nil).hasNothingToClean
        }
        let npm = ScanRow(.npmCache, .cleaned, kilobytes: 1000)
        var tools = ScanRow(.toolCaches, .measured, kilobytes: 0)
        #expect(hasNothing([npm, tools]))
        tools.result?.sizeKnown = false
        #expect(!hasNothing([npm, tools]), "its size couldn't be told")
        #expect(!hasNothing([npm, ScanRow(.toolCaches, .measured, kilobytes: 900)]))
        #expect(!hasNothing([npm, ScanRow(.toolCaches, .waiting, kilobytes: 0)]), "not measured yet")
        #expect(!hasNothing([]), "before the first scan")
    }

    @Test
    func `with nothing left here, it knows what the window still has, or may have`() {
        let caches = { (homebrew: ScanRow) in
            PanelCaches(Tally(ordered: [ScanRow(.npmCache, .cleaned, kilobytes: 1000), homebrew]), chosen: nil)
        }
        let left = caches(ScanRow(.homebrew, .measured, kilobytes: 900))
        #expect(left.hasNothingToClean && left.windowMayHaveMore)
        #expect(left.leftInWindow == [.homebrew])

        var unknown = ScanRow(.homebrew, .measured, kilobytes: 0)
        #expect(!caches(unknown).windowMayHaveMore)
        unknown.result?.sizeKnown = false
        for row in [unknown, ScanRow(.homebrew, .waiting, kilobytes: 0)] {
            #expect(caches(row).hasNothingToClean && caches(row).windowMayHaveMore)
            #expect(caches(row).leftInWindow.isEmpty, "nobody can tell")
        }
    }
}
