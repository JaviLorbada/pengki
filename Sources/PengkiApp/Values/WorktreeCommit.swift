import Foundation
import PengkiKit

/// When a worktree was last committed to, in the words its row and the
/// inspector use. A commit is all its date says, so it claims no more.
struct WorktreeCommit {
    /// Whole days on the calendar, so yesterday evening is yesterday; nil when
    /// git couldn't say.
    private let days: Int?
    /// The day in the same time zone, or "Today" could come with yesterday's.
    private let day: String?
    /// "committed 2 weeks ago".
    private let ago: String

    init(_ worktree: GitWorktree, now: Date = Date(), calendar: Calendar = .current) {
        let format = Date.ISO8601FormatStyle(timeZone: calendar.timeZone).year().month().day()
        self.day = worktree.lastCommit?.formatted(format)
        self.ago = worktree.lastCommitText(now: now)
        self.days = worktree.lastCommit.flatMap { date in
            calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day
        }
    }

    /// Whether it has been `staleDays` or more.
    func isOld(staleDays: Int) -> Bool {
        self.days.map { $0 >= staleDays } ?? false
    }

    /// "committed 2 weeks ago", or "committed 99 days ago" once it is flagged:
    /// a flag counts the days.
    func text(staleDays: Int) -> String {
        guard self.isOld(staleDays: staleDays), let when else {
            return self.ago
        }

        return "committed \(when)"
    }

    /// "12 days ago, 2026-12-18".
    var detail: String {
        guard let when, let day else {
            return "Git couldn't say."
        }

        return "\(when.prefix(1).uppercased())\(when.dropFirst()), \(day)"
    }

    private var when: String? {
        self.days.map { days in
            switch days {
            case ...0:
                "today"
            case 1:
                "yesterday"
            default:
                "\(days) days ago"
            }
        }
    }
}
