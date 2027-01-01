import Foundation
import PengkiKit

/// What the screens beside the Overview list, in their own words, but for the
/// day: here each says how long ago that was. A flag is theirs too, after
/// Settings' "Flag as unused after".
extension BigThing {
    init(_ xcode: InstalledXcode, staleDays: Int, now: Date) {
        let unused = DaysUnused(since: xcode.lastOpened, now: now, atLeast: staleDays)?.text
        self.init(
            place: .xcode(path: xcode.path),
            name: xcode.title,
            kilobytes: xcode.kilobytes,
            freedKilobytes: xcode.kilobytes,
            lastUse: xcode.isSelected
                ? "selected"
                : unused ?? xcode.lastOpened.map { "opened \(TimeAgo(now: now).text($0))" } ?? "last opened unknown",
            recency: xcode.isSelected ? .inUse : Recency(unused: unused != nil, isKnown: xcode.lastOpened != nil),
            status: StatusColor(xcode),
        )
    }

    init(_ runtime: SimulatorRuntime, staleDays: Int, now: Date) {
        let badge = runtime.badge(staleDays: staleDays)
        self.init(
            place: .runtime(id: runtime.id),
            name: runtime.title,
            kilobytes: runtime.kilobytes,
            freedKilobytes: runtime.kilobytes,
            lastUse: badge ?? runtime.lastUsedDay.map { "used \(TimeAgo(now: now).text(day: $0))" } ?? "never used",
            recency: Recency(unused: badge != nil, isKnown: runtime.daysSinceUsed != nil),
            status: StatusColor(runtime, staleDays: staleDays),
        )
    }

    init(_ simulator: Simulator, staleDays: Int, now: Date) {
        let badge = simulator.badge(staleDays: staleDays)
        self.init(
            place: .simulator(id: simulator.id),
            name: simulator.name,
            detail: simulator.detail,
            kilobytes: simulator.kilobytes,
            freedKilobytes: simulator.kilobytes,
            lastUse: simulator.isBooted
                ? "booted"
                : badge ?? simulator.lastUse(staleDays: staleDays, day: TimeAgo(now: now).text(day:)),
            recency: simulator.isBooted
                ? .inUse
                : Recency(unused: badge != nil, isKnown: simulator.daysSinceUsed != nil),
            status: StatusColor(simulator, staleDays: staleDays),
        )
    }

    /// One Pengki keeps frees nothing, and says why.
    init(_ worktree: GitWorktree, staleDays: Int, now: Date) {
        let badge = worktree.badge(staleDays: staleDays, now: now)
        // Without a badge, an old commit has changes after it, or may have:
        // nothing says how old those are.
        let isOld = DaysUnused(since: worktree.lastCommit, now: now, atLeast: staleDays) != nil
        self.init(
            place: .worktree(path: worktree.path),
            name: worktree.title,
            detail: worktree.caption,
            kilobytes: worktree.kilobytes,
            freedKilobytes: worktree.wouldLose == nil ? worktree.kilobytes : 0,
            lastUse: badge ?? worktree.lastCommit.map { "committed \(TimeAgo(now: now).text($0))" }
                ?? worktree.lastCommitText,
            recency: Recency(unused: badge != nil, isKnown: worktree.lastCommit != nil && !isOld),
            status: StatusColor(worktree, staleDays: staleDays, now: now),
        )
    }

    /// An install counts the days since it was last opened, as an Xcode does.
    init(_ entry: AndroidEntry, on screen: Screen, staleDays: Int, now: Date) {
        let opened = entry.kind == .studio ? entry.lastUsed : nil
        let unused = entry.badge(staleDays: staleDays, now: now)
            ?? DaysUnused(since: opened, now: now, atLeast: staleDays)?.text
        let lastUse = unused ?? AndroidWords.lastUse(entry, day: TimeAgo(now: now).text)
        self.init(
            place: .android(screen, path: entry.path),
            name: entry.title,
            detail: entry.detail.isEmpty ? nil : entry.detail,
            kilobytes: entry.kilobytes,
            freedKilobytes: entry.kilobytes,
            lastUse: lastUse,
            recency: Recency(unused: unused != nil, isKnown: lastUse != nil && entry.lastUsed != nil),
            status: StatusColor(entry, staleDays: staleDays, now: now),
        )
    }

    /// Nothing says when a coding agent last used what it keeps.
    init(_ part: AgentPart, of tool: AgentTool) {
        self.init(
            place: .agent(tool: tool.name, part.kind),
            name: part.kind.title,
            detail: tool.name,
            kilobytes: part.kilobytes,
            freedKilobytes: part.kilobytes,
            lastUse: nil,
            recency: nil,
            status: StatusColor(part),
        )
    }
}

extension Recency {
    /// Flagged, or recent when how long ago that was `isKnown`; nil when
    /// nothing says.
    fileprivate init?(unused: Bool, isKnown: Bool) {
        guard unused || isKnown else {
            return nil
        }

        self = unused ? .unused : .recent
    }
}
