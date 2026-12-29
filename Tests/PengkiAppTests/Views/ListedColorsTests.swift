import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// One of the biggest things and its line on its own screen, drawn, for each
/// kind of thing and each case where when it was last used says another color.
@MainActor
@Suite("The colors of a thing on its two screens")
struct ListedColorsTests {
    private let fake = FakeApp()
    private let staleDays = 30
    private let longAgo = Date(timeIntervalSince1970: 1_740_000_000)

    /// Draws both rows and both inspectors, and compares them.
    private func expectSameColors(
        _ thing: BigThing,
        _ status: StatusColor,
        row: some View,
        details: (some View)?,
        sourceLocation: SourceLocation = #_sourceLocation,
    ) throws {
        let drawn = DrawnColors(app: self.fake.app())
        let own = try drawn.row(row)
        let listed = try drawn.row(BigThingRowView(thing: thing, fraction: 1, isSelected: false) {})
        #expect(thing.status == status, sourceLocation: sourceLocation)
        #expect(listed.dot == own.dot, "dot", sourceLocation: sourceLocation)
        #expect(listed.bar == own.bar, "bar", sourceLocation: sourceLocation)
        if let details {
            let inspected = try drawn.inspector(BigThingDetailsView(thing: thing))
            #expect(try inspected == drawn.inspector(details), "inspector", sourceLocation: sourceLocation)
        }
    }

    @Test(arguments: [("Booted", 1, StatusColor.neutral), ("Shutdown", 98, .flagged), ("Shutdown", 1, .neutral)])
    func `a simulator, a booted one too`(state: String, daysAgo: Int, status: StatusColor) throws {
        let simulator = Simulator(named: "iPhone Air", state: state, kilobytes: 9, daysAgo: daysAgo)
        try self.expectSameColors(
            BigThing(simulator, staleDays: self.staleDays),
            status,
            row: SimulatorRowView(simulator: simulator, largest: 9, staleDays: self.staleDays, isSelected: false) {},
            details: SimulatorDetailsView(simulator: simulator, staleDays: self.staleDays),
        )
    }

    @Test(arguments: [(false, false, StatusColor.flagged), (true, true, .neutral), (false, true, .flagged)])
    func `a worktree, flagged when nothing keeps it and not when it is old`(
        isKept: Bool,
        isOld: Bool,
        status: StatusColor,
    ) throws {
        var worktree = GitWorktree(named: "fix-login", ignoredFiles: isKept ? [".env"] : [])
        worktree.lastCommit = isOld ? self.longAgo : Date()
        let thing = BigThing(worktree, staleDays: self.staleDays, now: Date())
        #expect(thing.recency == (isOld ? .unused : .recent))
        try self.expectSameColors(
            thing,
            status,
            row: WorktreeRowView(worktree: worktree, largest: 1),
            details: WorktreeDetailsView(worktree: worktree),
        )
    }

    @Test(arguments: [(98, StatusColor.flagged), (1, .neutral)])
    func `a runtime`(daysAgo: Int, status: StatusColor) throws {
        let runtime = SimulatorRuntime(
            id: "ios",
            identifier: "com.apple.CoreSimulator.SimRuntime.iOS-27-1",
            platform: "iOS",
            version: "27.1",
            build: "1",
            kilobytes: 9,
            lastUsedDay: "2026-10-01",
            daysSinceUsed: daysAgo,
            simulatorCount: 1,
        )
        try self.expectSameColors(
            BigThing(runtime, staleDays: self.staleDays),
            status,
            row: RuntimeRowView(runtime: runtime, largest: 9),
            details: RuntimeDetailsView(runtime: runtime),
        )
    }

    @Test(arguments: [true, false])
    func `an Xcode, the selected one and an unused one too`(isSelected: Bool) throws {
        let xcode = InstalledXcode(
            path: "/Applications/Xcode.app",
            version: "27.0",
            build: "1",
            kilobytes: 9,
            lastOpened: self.longAgo,
            isSelected: isSelected,
        )
        let thing = BigThing(xcode, staleDays: self.staleDays, now: Date())
        #expect(thing.recency == (isSelected ? .inUse : .unused))
        try self.expectSameColors(
            thing,
            .neutral,
            row: XcodeRowView(xcode: xcode, largest: 9),
            details: XcodeDetailsView(xcode: xcode, installedCount: 2),
        )
    }

    @Test(arguments: [(AndroidEntry.Kind.emulator, StatusColor.flagged), (.studio, .neutral), (.gradleCache, .neutral)])
    func `an Android entry, an unused install too`(kind: AndroidEntry.Kind, status: StatusColor) throws {
        let entry = AndroidEntry(kind: kind, path: "/a", title: "Pixel", kilobytes: 9, lastUsed: self.longAgo)
        try self.expectSameColors(
            BigThing(entry, on: .androidSDK, staleDays: self.staleDays, now: Date()),
            status,
            row: AndroidRowView(entry: entry, largest: 9),
            details: AndroidDetailsView(entry: entry),
        )
    }

    /// Its inspector has no dot.
    @Test
    func `a part of what a coding agent keeps`() throws {
        let part = AgentPart(kind: .history, paths: [], kilobytes: 9)
        try self.expectSameColors(
            BigThing(part, of: AgentTool(name: "Atlas", parts: [part])),
            .neutral,
            row: AgentPartRowView(part: part, largest: 9),
            details: EmptyView?.none,
        )
    }
}
