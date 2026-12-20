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
        let use = LastUse(row: self.row(item, lastModified: self.threeWeeksAgo), running: [], now: self.now)
        #expect(use.text == "\(verb) \(self.threeWeeks)")
    }

    @Test
    func `while Xcode is open, what it works in as it runs is in use now`() {
        let text = { (item: Item, running: Set<DeveloperApp>) in
            LastUse(row: self.row(item, lastModified: self.threeWeeksAgo), running: running, now: self.now).text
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
        let projectUse = LastUse(part: .folder(project.folder), of: derivedData, running: [.xcode], now: self.now)
        #expect(projectUse.text == "used \(self.threeWeeks)")
        #expect(LastUse(part: .moduleCache, of: derivedData, running: [.xcode], now: self.now).text == "in use now")

        let builds = ItemResult(
            item: .nodeModules,
            paths: ["/w/Atlas/node_modules"],
            kilobytes: 8,
            location: "",
            folderLastModified: ["/w/Atlas/node_modules": self.threeWeeksAgo],
        )
        let folderUse = LastUse(part: .folder("/w/Atlas/node_modules"), of: builds, running: [], now: self.now)
        #expect(folderUse.text == "changed \(self.threeWeeks)")
    }

    @Test
    func `nothing is said without a date, with nothing to clean, or once it is cleaned`() {
        #expect(LastUse(row: self.row(.homebrew, lastModified: nil), running: [], now: self.now).text == nil)
        let empty = self.row(.derivedData, lastModified: self.threeWeeksAgo, kilobytes: 0)
        #expect(LastUse(row: empty, running: [.xcode], now: self.now).text == nil)
        var cleaned = self.row(.swiftpmBuilds, lastModified: self.threeWeeksAgo)
        cleaned.state = .cleaned
        #expect(LastUse(row: cleaned, running: [], now: self.now).text == nil)
    }

    @Test
    func `a date after now, from a clock set wrong, reads as just now`() {
        let ahead = self.row(.swiftpmBuilds, lastModified: self.now.addingTimeInterval(3600))
        #expect(LastUse(row: ahead, running: [], now: self.now).text == "used just now")
    }

    @Test
    func `on its own line it starts with a capital`() {
        let use = LastUse(
            row: self.row(.derivedData, lastModified: self.threeWeeksAgo),
            running: [.xcode],
            now: self.now,
        )
        #expect(use.capitalized == "In use now")
    }
}
