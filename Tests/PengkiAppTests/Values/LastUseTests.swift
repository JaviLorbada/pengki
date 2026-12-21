import Foundation
import Testing
@testable import PengkiApp
@testable import PengkiKit

@Suite("Last use")
struct LastUseTests {
    private let now = Date(timeIntervalSince1970: 1_793_000_000)
    private var threeWeeksAgo: Date {
        self.now.addingTimeInterval(-21 * 24 * 3600)
    }

    private var threeWeeks: String {
        StatusText.relative(self.threeWeeksAgo, to: self.now)
    }

    private func row(_ item: Item, lastModified: Date?, kilobytes: Int64 = 2048) -> ScanRow {
        var row = ScanRow(item: item)
        row.state = .measured
        row.result = ItemResult(
            item: item,
            paths: ["/w/\(item.rawValue)"],
            kilobytes: kilobytes,
            location: "",
            lastModified: lastModified,
        )
        return row
    }

    /// Unused after this many days, as Settings' "Flag as unused after" says.
    private let unusedAfter = 30

    private func use(_ row: ScanRow, running: Set<DeveloperApp> = []) -> LastUse {
        LastUse(row: row, running: running, now: self.now, unusedAfter: self.unusedAfter)
    }

    private func use(_ part: ItemPart, of result: ItemResult, running: Set<DeveloperApp> = []) -> LastUse {
        LastUse(part: part, of: result, running: running, now: self.now, unusedAfter: self.unusedAfter)
    }

    /// Each item, and whether its tool writes to it as it works, so that a
    /// change is a use, or only as it installs or downloads, so that a
    /// change is all the date says.
    static let verbs: [(Item, String)] = [
        (.derivedData, "used"),
        (.compilationCache, "used"),
        (.simulators, "changed"),
        (.deviceInstalls, "used"),
        (.deviceSupport, "changed"),
        (.swiftpmCache, "changed"),
        (.sourcePackages, "changed"),
        (.swiftpmBuilds, "used"),
        (.xcodeBuilds, "used"),
        (.gradleBuilds, "used"),
        (.cocoapodsPods, "changed"),
        (.cargoBuilds, "used"),
        (.nodeModules, "changed"),
        (.npmCache, "changed"),
        (.homebrew, "changed"),
        (.toolCaches, "changed"),
    ]

    @Test
    func `every item says whether a change is a use`() {
        #expect(Self.verbs.map(\.0) == Item.allCases)
    }

    @Test(arguments: verbs)
    func `a build writes as it works, so its change is a use, and an install's is only a change`(
        _ item: Item,
        _ verb: String,
    ) {
        #expect(self.use(self.row(item, lastModified: self.threeWeeksAgo)).text == "\(verb) \(self.threeWeeks)")
    }

    @Test
    func `while Xcode is open, what it works in as it runs is in use now`() {
        let text = { (item: Item, running: Set<DeveloperApp>) in
            self.use(self.row(item, lastModified: self.threeWeeksAgo), running: running).text
        }
        for item in [Item.derivedData, .compilationCache, .sourcePackages] {
            #expect(text(item, [.xcode]) == "in use now", "\(item)")
        }
        #expect(text(.derivedData, [.simulator]) == "used \(self.threeWeeks)")
        // Xcode open says nothing of old device support, and a simulator
        // without a runtime can't run.
        #expect(text(.deviceSupport, [.xcode, .simulator]) == "changed \(self.threeWeeks)")
        #expect(text(.simulators, [.xcode, .simulator]) == "changed \(self.threeWeeks)")
        #expect(text(.nodeModules, [.xcode]) == "changed \(self.threeWeeks)")
    }

    @Test
    func `a part says when it last changed, and a DerivedData project isn't in use while Xcode works on another`() {
        let project = DerivedDataProject(
            name: "Atlas/Atlas",
            status: .built("2026-10-05"),
            kilobytes: 8,
            folder: "/dd/Atlas-abc",
            workspacePath: "/w/Atlas/Atlas.xcodeproj",
            lastModified: self.threeWeeksAgo,
        )
        let derivedData = ItemResult(
            item: .derivedData,
            paths: ["/dd"],
            kilobytes: 8,
            location: "",
            derivedData: DerivedDataBreakdown(projects: [project]),
        )
        #expect(self.use(.folder(project.folder), of: derivedData, running: [.xcode]).text == "used \(self.threeWeeks)")
        #expect(self.use(.moduleCache, of: derivedData, running: [.xcode]).text == "in use now")

        let builds = ItemResult(
            item: .nodeModules,
            paths: ["/w/Atlas/node_modules"],
            kilobytes: 8,
            location: "",
            folderLastModified: ["/w/Atlas/node_modules": self.threeWeeksAgo],
        )
        #expect(self.use(.folder("/w/Atlas/node_modules"), of: builds).text == "changed \(self.threeWeeks)")
    }

    @Test
    func `a gone project's folder says so, and nothing builds into it again`() {
        let gone = DerivedDataProject(
            name: "WeatherDemo/WeatherDemo",
            status: .gone,
            kilobytes: 8,
            folder: "/dd/WeatherDemo-abc",
            workspacePath: "/w/WeatherDemo/WeatherDemo.xcodeproj",
            lastModified: self.now.addingTimeInterval(-3600),
        )
        let derivedData = ItemResult(
            item: .derivedData,
            paths: ["/dd"],
            kilobytes: 8,
            location: "",
            derivedData: DerivedDataBreakdown(projects: [gone]),
        )
        let use = self.use(.folder(gone.folder), of: derivedData, running: [.xcode])
        #expect(use.text == "project gone")
        #expect(use.recency == .unused)
    }

    @Test
    func `nothing is said without a date, with nothing to clean, or once it is cleaned`() {
        #expect(self.use(self.row(.homebrew, lastModified: nil)).text == nil)
        let empty = self.row(.derivedData, lastModified: self.threeWeeksAgo, kilobytes: 0)
        #expect(self.use(empty, running: [.xcode]).text == nil)
        var cleaned = self.row(.swiftpmBuilds, lastModified: self.threeWeeksAgo)
        cleaned.state = .cleaned
        #expect(self.use(cleaned).text == nil)
    }

    @Test
    func `once unused, it counts the days, as the other screens' flags do`() {
        let text = { (item: Item, daysAgo: Double) in
            self.use(self.row(item, lastModified: self.now.addingTimeInterval(-daysAgo * 24 * 3600))).text
        }
        #expect(text(.derivedData, 144.5) == "144 days unused")
        #expect(text(.derivedData, 30) == "30 days unused")
        #expect(text(.derivedData, 29.9)?.hasPrefix("used ") == true, "nothing to flag yet")
        #expect(text(.swiftpmCache, 210) == "210 days unchanged", "a change is all its date says")
    }

    @Test
    func `a date after now, from a clock set wrong, reads as just now`() {
        let ahead = self.row(.swiftpmBuilds, lastModified: self.now.addingTimeInterval(3600))
        #expect(self.use(ahead).text == "used just now")
    }

    @Test
    func `its label says in use now, used recently, or unused after Settings' days`() {
        let recency = { (daysAgo: Double, running: Set<DeveloperApp>) in
            let date = self.now.addingTimeInterval(-daysAgo * 24 * 3600)
            return self.use(self.row(.derivedData, lastModified: date), running: running).recency
        }
        #expect(recency(400, [.xcode]) == .inUse)
        #expect(recency(-1, []) == .recent)
        #expect(recency(29.9, []) == .recent)
        #expect(recency(30, []) == .unused)
        #expect(self.use(self.row(.homebrew, lastModified: nil)).recency == nil)
    }

    @Test
    func `to sort by, its date is when it last changed, or now while it is in use`() {
        let derivedData = self.row(.derivedData, lastModified: self.threeWeeksAgo)
        #expect(self.use(derivedData).lastTouched == self.threeWeeksAgo)
        #expect(self.use(derivedData, running: [.xcode]).lastTouched == self.now)
        let ahead = self.row(.swiftpmBuilds, lastModified: self.now.addingTimeInterval(3600))
        #expect(self.use(ahead).lastTouched == self.now)
        #expect(self.use(self.row(.homebrew, lastModified: nil)).lastTouched == nil)
    }
}
