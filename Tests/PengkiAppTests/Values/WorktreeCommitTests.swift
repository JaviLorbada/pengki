import Foundation
import PengkiKit
import Testing
@testable import PengkiApp

@Suite("When a worktree was last committed to")
struct WorktreeCommitTests {
    private let calendar: Calendar
    private let now: Date

    init() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Amsterdam"))
        self.calendar = calendar
        let halfPastMidnight = DateComponents(year: 2026, month: 12, day: 30, hour: 0, minute: 30)
        self.now = try #require(calendar.date(from: halfPastMidnight))
    }

    private func commit(hoursAgo: Double?) -> WorktreeCommit {
        var worktree = GitWorktree(named: "fix-login")
        worktree.lastCommit = hoursAgo.map { self.now.addingTimeInterval(-$0 * 3600) }
        return WorktreeCommit(worktree, now: self.now, calendar: self.calendar)
    }

    @Test(arguments: [
        (0.25, "committed 15 minutes ago", "Today, 2026-12-30"),
        // Last evening, less than a day ago.
        (3.0, "committed 3 hours ago", "Yesterday, 2026-12-29"),
        (288.0, "committed last week", "12 days ago, 2026-12-18"),
        (3600.0, "committed 150 days ago", "150 days ago, 2026-08-02"),
        // A clock that was ahead.
        (-30.0, "committed just now", "Today, 2026-12-31"),
    ])
    func `its row says how long ago, in days once it is flagged, and the inspector the day`(
        hoursAgo: Double,
        text: String,
        detail: String,
    ) {
        #expect(self.commit(hoursAgo: hoursAgo).text(staleDays: 30) == text)
        #expect(self.commit(hoursAgo: hoursAgo).detail == detail)
    }

    @Test
    func `it is old from the setting's days on`() {
        #expect(self.commit(hoursAgo: 30 * 24).isOld(staleDays: 30))
        #expect(!self.commit(hoursAgo: 29 * 24).isOld(staleDays: 30))
    }

    @Test
    func `without a date it claims nothing`() {
        let unknown = self.commit(hoursAgo: nil)
        #expect(unknown.text(staleDays: 0) == "last commit unknown" && unknown.detail == "Git couldn't say.")
        #expect(!unknown.isOld(staleDays: 0))
    }
}
