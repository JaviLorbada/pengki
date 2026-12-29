import Foundation
import Testing
@testable import PengkiKit

@Suite("JSON report")
struct JSONReportTests {
    private let projects = JSONReport.Projects(searched: ["/Users/you/Projects"], missing: [], outsideHome: [])

    @Test
    func `the guide's example is what the report prints`() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let guide = try String(contentsOf: root.appending(path: "docs/guide.md"), encoding: .utf8)
        let example = try #require(guide.split(separator: "```json\n").last?.split(separator: "```").first)
        let atlas = "/Users/you/Projects/Atlas/.build"
        let report = JSONReport(
            projectFolders: self.projects,
            results: [
                ItemResult(
                    item: .swiftpmBuilds,
                    paths: [atlas],
                    kilobytes: 3_145_728,
                    location: ".build next to a Package.swift, in project folders and worktrees",
                    folderKilobytes: [atlas: 3_145_728],
                ),
                ItemResult(
                    item: .homebrew,
                    paths: [],
                    kilobytes: 0,
                    location: "brew cleanup --prune=all took too long to answer",
                    sizeKnown: false,
                ),
            ],
            freeBytes: 48_318_382_080,
            warnings: ["Skipped ~/Projects/Mill/.build: it holds a git repository, checkout."],
        )

        #expect(try report.text() == example)
    }

    @Test
    func `a size partly known is what could be measured, and the folder that couldn't be is null`() throws {
        let report = try self.report([ItemResult(
            item: .deviceSupport,
            paths: ["/a", "/b"],
            kilobytes: 8,
            location: "",
            sizeKnown: false,
            folderKilobytes: ["/a": 8, "/b": 0],
        )])
        let item = try #require(report.items.first)

        #expect(item["bytes"] as? Int == 8192)
        #expect(item["sizeKnown"] as? Bool == false)
        let folders = try #require(item["folders"] as? [[String: Any]])
        #expect(folders[0]["bytes"] as? Int == 8192)
        #expect(folders[1]["bytes"] is NSNull)
    }

    @Test
    func `the total and the free space are null when nothing says, and 0 only when they are 0`() throws {
        let unknown = ItemResult(item: .homebrew, paths: [], kilobytes: 0, location: "", sizeKnown: false)
        let nothing = try self.report([unknown], freeBytes: nil)
        #expect(nothing.object["totalBytes"] is NSNull)
        #expect(nothing.object["freeBytes"] is NSNull)

        let clean = try self.report([ItemResult(item: .npmCache, paths: [], kilobytes: 0, location: "")])
        #expect(clean.object["totalBytes"] as? Int == 0)
        #expect(clean.object["totalKnown"] as? Bool == true)
    }

    private func report(_ results: [ItemResult], freeBytes: Int64? = 0) throws -> ReadReport {
        try ReadReport(JSONReport(
            projectFolders: self.projects,
            results: results,
            freeBytes: freeBytes,
            warnings: [],
        ).text())
    }
}

@Suite("pengki --json")
struct JSONSessionTests {
    @Test
    func `prints only the report, with every item, and deletes nothing`() async throws {
        let mac = FakeMac()
        let home = mac.home
        let homeReal = try #require(FileSystem.physicalDirectory(home.home))
        home.fill(home.path(FakeHome.derivedData))
        home.touch("\(home.projects)/App/package.json")
        home.fill("\(home.projects)/App/node_modules/dependency/.git")
        mac.tools.freeBytes = 5_000_000
        let run = await mac.pengki(["--json", "--skip", "homebrew", "--projects", "~/Workspace:~/Missing"])
        let report = try ReadReport(run.standardOutput)

        #expect(run.status == 0)
        #expect(run.standardError.isEmpty, "warnings go in the report")
        #expect(report.object["warnings"] as? [String]
            == ["Skipped \(homeReal)/Workspace/App/node_modules: it holds a git repository, dependency."])
        #expect(report.object["freeBytes"] as? Int == 5_000_000)
        #expect(report.object["projectFolders"] as? [String: [String]]
            == ["searched": ["\(homeReal)/Workspace"], "missing": [home.path("Missing")], "outsideHome": []])
        #expect(report.items.compactMap { $0["id"] as? String }
            == Item.allCases.filter { $0 != .homebrew }.map(\.rawValue))
        let derivedData = try #require(report.items.first?["folders"] as? [[String: Any]])
        #expect(derivedData.map { $0["bytes"] as? Int } == [4096])
        #expect(home.isDirectory(home.path(FakeHome.derivedData)))
        #expect(!mac.tools.log.contains("xcrun simctl runtime list -j"), "it has no Xcodes or runtimes")
    }

    @Test(arguments: [["--json", "--run"], ["--run", "--yes", "--json"], ["--json", "-y"]])
    func `with a cleaning flag it is an error`(arguments: [String]) {
        #expect(CommandLineOptions.check(arguments)
            == .failure("--json only reports, so it can't go with --run or --yes"))
    }

    @Test
    func `a session handed both still only reports`() async {
        let mac = FakeMac()
        let cache = mac.home.fill(mac.home.path("Library/Caches/org.swift.swiftpm"))
        let status = await CommandLineSession.run(
            CommandLineOptions(run: true, yes: true, json: true),
            environment: mac.home.environment,
            dependencies: Dependencies(tools: mac.tools.tools),
            terminal: BufferTerminal(),
        )

        #expect(status == 0)
        #expect(mac.home.isDirectory(cache))
    }

    @Test(arguments: [
        (["--json", "--skip", "nope"], getuid(), "Unknown item 'nope'"),
        (["--json"], 0, "with sudo"),
    ])
    func `when it can't scan, only standard error says why, and the status is 1`(
        arguments: [String],
        user: uid_t,
        reason: String,
    ) async {
        let run = await FakeMac().pengki(arguments, effectiveUserID: user)
        #expect(run.status == 1)
        #expect(run.standardOutput.isEmpty)
        #expect(run.standardError.contains(reason))
    }

    @Test
    func `devclean has no --json, as the script has none`() async {
        let run = await FakeMac().devclean("--json")
        #expect(run.status == 1)
        #expect(run.output == "devclean: Unknown option: --json (see devclean --help)\n")
        #expect(!CommandLineOptions.usage(.original).contains("--json"))
        #expect(CommandLineOptions.usage().contains("  --json           Print the report as JSON"))
    }
}

/// A JSON report as a script reads it.
private struct ReadReport {
    let object: [String: Any]
    let items: [[String: Any]]

    init(_ text: String) throws {
        self.object = try #require(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
        self.items = try #require(self.object["items"] as? [[String: Any]])
    }
}
