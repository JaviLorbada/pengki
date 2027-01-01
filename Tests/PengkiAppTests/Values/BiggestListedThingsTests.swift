import Foundation
import Testing
@testable import PengkiApp
@testable import PengkiKit

@Suite("The biggest things beside the Overview's")
struct BiggestListedThingsTests {
    /// The sample data's today.
    private let now = Date(timeIntervalSince1970: 1_792_000_000)

    private func daysAgo(_ days: Double) -> Date {
        self.now.addingTimeInterval(-days * 24 * 3600)
    }

    private func list(
        _ filter: ThingsFilter = .everything,
        rows: [ScanRow] = [],
        extras: Extras? = nil,
        android: AndroidReport? = nil,
        agents: [AgentTool]? = nil,
    ) -> [BigThing] {
        BiggestThings(
            rows: rows,
            extras: extras,
            android: android,
            agents: agents,
            running: [],
            now: self.now,
            staleDays: 30,
        ).list(filter)
    }

    private func xcode(_ version: String, kilobytes: Int64, opened: Double?, selected: Bool = false) -> InstalledXcode {
        InstalledXcode(
            path: "/Applications/Xcode-\(version).app",
            version: version,
            build: "1",
            kilobytes: kilobytes,
            lastOpened: opened.map(self.daysAgo),
            isSelected: selected,
        )
    }

    @Test
    func `every screen's things come in one list, each on its own screen`() {
        let things = self.list(
            rows: [
                ScanRow(.npmCache, .measured, kilobytes: 9_000_000),
                ScanRow(.simulators, .measured, kilobytes: 8192),
            ],
            extras: Extras(
                xcodes: [self.xcode("27.0", kilobytes: 9_500_000, opened: 3)],
                runtimes: Array(sampleExtras.runtimes.prefix(1)),
                worktrees: Array(sampleWorktrees.suffix(3).prefix(1)),
                simulators: Array(sampleSimulators.suffix(1)),
            ),
            android: AndroidReport(
                studios: sampleAndroid.studios,
                emulators: sampleAndroid.emulators,
                gradleCaches: sampleAndroid.gradleCaches,
            ),
            agents: [AgentTool(name: "Atlas", parts: [AgentPart(kind: .history, paths: [], kilobytes: 8_000_000)])],
        )
        #expect(things.map(\.name) == [
            "Xcode 27.0 (1)", "npm cache", "History", "iOS 27.1 (24A94401)", "Pixel 10 Pro With A Long Name",
            "Dependency and build caches", "Android Studio Preview With A Long Name 2025.3",
            "marble-game-exploration-2c9287", "iPhone 17",
        ])
        #expect(things.map(\.place.screen) == [
            .xcodeVersions, .cache(.npm), .agentTool("Atlas"), .simulatorRuntimes, .androidSDK, .gradleCaches,
            .androidStudios, .worktrees, .simulators,
        ])
    }

    @Test
    func `what no screen lists comes among the others by its size, and is never flagged`() {
        let old = LargeThing(
            path: "/h/Documents/Old",
            kind: .folder,
            kilobytes: 9_200_000,
            lastModified: self.daysAgo(900),
        )
        let xcodes = [
            self.xcode("27.0", kilobytes: 9_500_000, opened: 3),
            self.xcode("26.4", kilobytes: 9_000_000, opened: 90),
        ]
        let list = { (filter: ThingsFilter) in
            BiggestThings(
                rows: [],
                extras: Extras(xcodes: xcodes),
                found: [FoundThing(thing: old)],
                home: "/h",
                running: [],
                now: self.now,
                staleDays: 30,
            )
            .list(filter)
            .map(\.name)
        }
        #expect(list(.everything) == ["Xcode 27.0 (1)", "Old", "Xcode 26.4 (1)"])
        #expect(list(.gatheringDust) == ["Xcode 26.4 (1)"])
    }

    @Test
    func `gathering dust has only what is flagged as unused, in its screen's words`() {
        let things = self.list(
            .gatheringDust,
            extras: Extras(
                xcodes: [
                    self.xcode("26.4", kilobytes: 11_000_000, opened: 156),
                    self.xcode("27.0", kilobytes: 12_000_000, opened: 3),
                ],
                runtimes: sampleExtras.runtimes,
                simulators: sampleSimulators,
            ),
            android: sampleAndroid,
        )
        #expect(things.allSatisfy { $0.recency == .unused })
        #expect(things.map(\.lastUse) == [
            "156 days unused", "601 days unused", "235 days unused, no simulators", "54 days unused",
            "98 days unused", "601 days unused", "30 days unused", "runtime gone",
        ])
    }

    @Test
    func `every screen's things say how long ago, and no date`() {
        let extras = Extras(
            xcodes: [self.xcode("27.0", kilobytes: 9000, opened: 3)],
            runtimes: sampleExtras.runtimes,
            worktrees: sampleWorktrees,
            simulators: sampleSimulators,
        )
        let words = self.list(.everything, extras: extras, android: sampleAndroid).compactMap(\.lastUse)
        #expect(words.contains("opened 3 days ago") && words.contains { $0.hasPrefix("committed ") })
        #expect(words.allSatisfy { !$0.contains(/\d{4}-\d\d/) }, "a date is in \(words)")
    }

    @Test
    func `an Android Studio not opened for 30 days is flagged, as an Xcode is`() {
        let studios = [("Old", 30.0), ("New", 29)].map { name, days in
            AndroidEntry(
                kind: .studio,
                path: "/Applications/\(name).app",
                title: name,
                kilobytes: 5,
                lastUsed: self.daysAgo(days),
            )
        }
        let extras = Extras(xcodes: [
            self.xcode("26.4", kilobytes: 4, opened: 30),
            self.xcode("27.0", kilobytes: 4, opened: 29),
        ])
        let dust = self.list(.gatheringDust, extras: extras, android: AndroidReport(studios: studios))
        #expect(dust.map(\.name) == ["Old", "Xcode 26.4 (1)"])
        #expect(dust.map(\.lastUse) == ["30 days unused", "30 days unused"])
    }

    @Test
    func `the selected Xcode and a booted simulator come last, however big or long unused`() {
        let things = self.list(extras: Extras(
            xcodes: [self.xcode("27.2", kilobytes: 90, opened: 400, selected: true)],
            simulators: [
                Simulator(named: "Booted", state: "Booted", kilobytes: 80, daysAgo: 60),
                Simulator(named: "Idle", kilobytes: 1, daysAgo: 2),
            ],
        ))
        #expect(things.map(\.name) == ["Idle", "Xcode 27.2 (1)", "Booted"])
        #expect(things.map(\.lastUse).suffix(2) == ["selected", "booted"])
        #expect(things.map(\.recency) == [.recent, .inUse, .inUse])
    }

    @Test
    func `a worktree Pengki keeps frees nothing, comes last, and says why`() throws {
        let things = self.list(extras: Extras(worktrees: [
            GitWorktree(named: "kept", ignoredFiles: [".env"]),
            GitWorktree(named: "removable"),
        ]))
        #expect(things.map(\.name) == ["removable", "kept"])
        #expect(things.map(\.freedKilobytes) == [623_000, 0])
        let kept = try #require(things.last)
        #expect(kept.kilobytes == 623_000)
        #expect(kept.detail == ".env, ignored by git")
    }

    @Test
    func `without a date nothing is claimed, and it gathers no dust`() {
        let agents = [AgentTool(name: "Atlas", parts: [AgentPart(kind: .sandboxImages, paths: [], kilobytes: 5)])]
        var worktree = GitWorktree(named: "undated")
        worktree.kilobytes = 7
        worktree.lastCommit = nil
        let extras = Extras(xcodes: [self.xcode("26.0", kilobytes: 9, opened: nil)], worktrees: [worktree])
        let things = self.list(extras: extras, agents: agents)
        #expect(things.map(\.lastUse) == ["last opened unknown", "last commit unknown", nil])
        #expect(things.allSatisfy { $0.recency == nil })
        #expect(self.list(.gatheringDust, extras: extras, agents: agents).isEmpty)
    }

    @Test(arguments: [0, 1, nil])
    func `a worktree with an old commit is never called recent, whatever git says of its changes`(changes: Int?) {
        let recencies = [29.0, 45].map { days in
            var worktree = GitWorktree(named: "kite")
            worktree.lastCommit = self.daysAgo(days)
            worktree.changes = changes
            return self.list(extras: Extras(worktrees: [worktree])).first?.recency
        }
        #expect(recencies == [.recent, changes == 0 ? .unused : nil])
    }

    @Test
    func `a last use whose age isn't known is never called recent`() {
        let runtime = SimulatorRuntime(
            id: "ios",
            identifier: "com.apple.CoreSimulator.SimRuntime.iOS-27-1",
            platform: "iOS",
            version: "27.1",
            build: "1",
            kilobytes: 2,
            lastUsedDay: "yesterday",
            daysSinceUsed: nil,
            simulatorCount: 1,
        )
        let simulator = Simulator(
            id: "phone",
            name: "iPhone",
            runtime: "iOS 27.1",
            state: "Shutdown",
            kilobytes: 1,
            lastUsedDay: "yesterday",
            daysSinceUsed: nil,
            deviceSet: .default,
            isAvailable: true,
        )
        let things = self.list(extras: Extras(runtimes: [runtime], simulators: [simulator]))
        #expect(things.map(\.lastUse) == ["used yesterday", "used yesterday"])
        #expect(things.allSatisfy { $0.recency == nil })
    }
}
