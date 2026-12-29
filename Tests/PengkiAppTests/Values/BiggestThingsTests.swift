import Foundation
import Testing
@testable import PengkiApp
@testable import PengkiKit

@Suite("The biggest things")
struct BiggestThingsTests {
    private let now = Date(timeIntervalSince1970: 1_792_000_000)

    private func daysAgo(_ days: Double) -> Date {
        self.now.addingTimeInterval(-days * 24 * 3600)
    }

    private func row(_ result: ItemResult) -> ScanRow {
        ScanRow(item: result.item, state: .measured, result: result)
    }

    private func list(
        _ filter: ThingsFilter = .everything,
        rows: [ScanRow],
        running: Set<DeveloperApp> = [],
        staleDays: Int = 30,
    ) -> [BigThing] {
        BiggestThings(rows: rows, running: running, now: self.now, staleDays: staleDays).list(filter)
    }

    /// Two projects' `node_modules`, the smaller untouched for 40 days.
    private var nodeModules: ScanRow {
        self.row(ItemResult(
            item: .nodeModules,
            paths: ["/w/atlas/node_modules", "/w/kite/node_modules"],
            kilobytes: 9500,
            location: "",
            folderKilobytes: ["/w/atlas/node_modules": 9000, "/w/kite/node_modules": 500],
            folderLastModified: ["/w/atlas/node_modules": self.daysAgo(2), "/w/kite/node_modules": self.daysAgo(40)],
        ))
    }

    private func thing(_ name: String, frees: Int64, of kilobytes: Int64, _ recency: Recency? = nil) -> BigThing {
        BigThing(
            place: .item(.npmCache, .folder(name)),
            name: name,
            kilobytes: kilobytes,
            freedKilobytes: frees,
            lastUse: nil,
            recency: recency,
            status: StatusColor(lastUse: recency),
        )
    }

    @Test(arguments: [0, 3072] as [Int64])
    func `a folder that just changed is listed after the rest, as one in use is`(settled: Int64) {
        let builds = RecentBuilds()
        let things = BiggestThings(rows: [builds.row(settled: settled)], running: [], now: builds.now, staleDays: 30)
            .list(.everything)
        #expect(things.map(\.name) == (settled > 0 ? ["Atlas", "fix-login"] : ["fix-login"]))
        #expect(things.last?.lastUse == "changed \(builds.ago)")
        #expect(things.last?.status == .caution)
        #expect(things.last?.kilobytes == 1024)
        #expect(self.thing("a", frees: 1, of: 1).comes(before: self.thing("b", frees: 9, of: 9, .justChanged)))
    }

    @Test
    func `what frees the most comes first, and anything in use last`() {
        let things = [
            self.thing("in use", frees: 90, of: 90, .inUse),
            self.thing("kept", frees: 0, of: 80),
            self.thing("small", frees: 10, of: 10, .unused),
            self.thing("bigger", frees: 10, of: 20),
            self.thing("large", frees: 30, of: 30, .recent),
            self.thing("another small", frees: 10, of: 10),
        ]
        #expect(things.sorted { $0.comes(before: $1) }.map(\.name) == [
            "large", "bigger", "another small", "small", "kept", "in use",
        ])
    }

    @Test
    func `each folder of an item is a thing of its own, with when it was used`() {
        let things = self.list(rows: [self.nodeModules, self.row(ItemResult(.npmCache, kilobytes: 1000))])
        #expect(things.map(\.name) == ["atlas", "npm cache", "kite"])
        #expect(things.map(\.detail) == ["node_modules folders", nil, "node_modules folders"])
        #expect(things.map(\.recency) == [.recent, nil, .unused])
        #expect(things.last?.lastUse == "40 days unchanged")
    }

    @Test
    func `a project's only build folder still goes by the project`() {
        let things = self.list(rows: [self.row(ItemResult(
            item: .swiftpmBuilds,
            paths: ["/w/kite/.build"],
            kilobytes: 70,
            location: "",
            folderKilobytes: ["/w/kite/.build": 70],
        ))])
        #expect(things.map(\.name) == ["kite"])
        #expect(things.map(\.place) == [.item(.swiftpmBuilds, .folder("/w/kite/.build"))])
    }

    @Test
    func `only what is unused for as long as Settings says gathers dust`() {
        let names = { (days: Int) in self.list(.gatheringDust, rows: [self.nodeModules], staleDays: days).map(\.name) }
        #expect(names(40) == ["kite"])
        #expect(names(41).isEmpty)
    }

    @Test
    func `what Xcode works in now says so, and gathers no dust`() {
        let cache = self.row(ItemResult(.compilationCache, kilobytes: 90000, lastModified: self.daysAgo(100)))
        let things = self.list(rows: [cache, self.nodeModules], running: [.xcode])
        #expect(things.map(\.name) == ["atlas", "kite", "Shared Xcode compilation cache"])
        #expect(things.last?.lastUse == "in use now")
        #expect(self.list(.gatheringDust, rows: [cache], running: [.xcode]).isEmpty)
        #expect(self.list(.gatheringDust, rows: [cache]).map(\.lastUse) == ["100 days unused"])
    }

    @Test(arguments: [Item.compilationCache, .sourcePackages])
    func `each of several shared caches is in use while Xcode is open, as a single one is`(_ item: Item) {
        let paths = ["/caches/one/shared", "/caches/two/shared"]
        let caches = self.row(ItemResult(
            item: item,
            paths: paths,
            kilobytes: 180_000,
            location: "",
            folderKilobytes: Dictionary(uniqueKeysWithValues: paths.map { ($0, 90000) }),
            folderLastModified: Dictionary(uniqueKeysWithValues: paths.map { ($0, self.daysAgo(100)) }),
        ))
        #expect(self.list(rows: [caches], running: [.xcode]).map(\.lastUse) == ["in use now", "in use now"])
        #expect(self.list(.gatheringDust, rows: [caches], running: [.xcode]).isEmpty)
        #expect(self.list(.gatheringDust, rows: [caches]).count == 2, "their own dates, with Xcode closed")
    }

    @Test
    func `DerivedData gives its projects, its shared caches and each folder in Other`() {
        var breakdown = DerivedDataBreakdown(
            compilationCacheKilobytes: 400,
            otherKilobytes: 350,
            projects: [DerivedDataProject(
                name: "atlas-2/Atlas",
                status: .gone,
                kilobytes: 500,
                folder: "/dd/Atlas",
                workspacePath: "/w/atlas-2/Atlas.xcodeproj",
            )],
        )
        breakdown.otherFolders = ["/dd/SymbolCache.noindex": 300]
        let things = self.list(rows: [self.row(ItemResult(
            item: .derivedData,
            paths: ["/dd"],
            kilobytes: 1250,
            location: "",
            derivedData: breakdown,
        ))])
        #expect(things.map(\.name) == ["atlas-2", "Shared compilation cache", "SymbolCache.noindex"])
        #expect(things.map(\.kilobytes) == [500, 400, 300])
        #expect(things.map(\.lastUse) == ["project gone", nil, nil])
        #expect(things.allSatisfy { $0.detail == "Xcode DerivedData" })
    }

    /// As an older version saved it: no dates, and no size for each folder in Other.
    @Test(arguments: [nil, ["/dd/Atlas": 500, "/dd/SymbolCache.noindex": 300]] as [[String: Int64]?])
    func `DerivedData from an older scan keeps its Other, and the day a project last built`(
        folderKilobytes: [String: Int64]?,
    ) {
        let things = self.list(rows: [self.row(ItemResult(
            item: .derivedData,
            paths: folderKilobytes?.keys.sorted() ?? ["/dd"],
            kilobytes: 800,
            location: "",
            derivedData: DerivedDataBreakdown(otherKilobytes: 300, projects: [DerivedDataProject(
                name: "atlas/Atlas",
                status: .built("2026-10-05"),
                kilobytes: 500,
                folder: "/dd/Atlas",
                workspacePath: "/w/atlas/Atlas.xcodeproj",
            )]),
            folderKilobytes: folderKilobytes,
        ))])
        #expect(things.map(\.name) == ["atlas", "Other"])
        #expect(things.map(\.kilobytes) == [500, 300])
        #expect(things.map(\.lastUse) == ["built 2026-10-05", nil])
    }

    @Test(arguments: [["/w/kite/.build"], ["/w/atlas/.build", "/w/kite/.build"]])
    func `an item whose folders an older scan didn't measure one by one is listed whole`(_ paths: [String]) {
        let things = self.list(rows: [
            self.row(ItemResult(item: .swiftpmBuilds, paths: paths, kilobytes: 70, location: "")),
        ])
        #expect(things.map(\.place) == [.item(.swiftpmBuilds, nil)])
        #expect(things.map(\.kilobytes) == [70])
    }

    @Test
    func `an empty item, one not measured yet and simulators without a runtime aren't listed`() {
        let things = self.list(rows: [
            self.row(ItemResult(item: .homebrew, paths: [], kilobytes: 10, location: "")),
            self.row(ItemResult(.simulators, kilobytes: 8192)),
            self.row(ItemResult(.toolCaches, kilobytes: 0)),
            ScanRow(.npmCache, .measuring, kilobytes: 50),
        ])
        #expect(things.map(\.place) == [.item(.homebrew, nil)])
    }

    @Test(arguments: [ScanRow.State.waiting, .measuring])
    func `an item stays listed with the last scan's size until this scan has measured it`(_ state: ScanRow.State) {
        let things = self.list(rows: [ScanRow(.deviceSupport, state, kilobytes: 2, previous: 5)])
        #expect(things.map(\.place) == [.item(.deviceSupport, nil)])
        #expect(things.map(\.kilobytes) == [5])
    }
}
