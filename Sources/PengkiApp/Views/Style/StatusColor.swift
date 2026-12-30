import SwiftUI

/// What a status says, in the one color the app gives it on every screen,
/// so a badge, a dot or a line reads before its words do. Views take a
/// status's color from here, never a hue of their own, and a color that
/// should mean something new changes here and everywhere at once.
/// docs/design.md has the table.
enum StatusColor: CaseIterable {
    /// Active right now: a booted simulator, the selected Xcode, an item in
    /// use now.
    case active
    /// Nothing to flag.
    case neutral
    /// Needs a look: unused or stale, or an action that was blocked or failed.
    case flagged
    /// Done: cleaned, in the Trash.
    case done
    /// Careful before acting: a folder holds a git repository or an Xcode
    /// archive, or just changed and may be in a build, the scan left notes.
    case caution

    /// Flagged, or nothing to flag: what a row's dot and tint say about a
    /// runtime, a simulator or a worktree.
    init(flagged: Bool) {
        self = flagged ? .flagged : .neutral
    }

    /// What a last use says: active while in use now, careful when it just
    /// changed or holds an archive, flagged once unused, and nothing to flag when used recently or
    /// without a date.
    init(lastUse recency: Recency?) {
        switch recency {
        case .inUse:
            self = .active
        case .justChanged,
             .holdsArchive:
            self = .caution
        case .unused:
            self = .flagged
        case .recent,
             nil:
            self = .neutral
        }
    }

    /// Whether its words sit on a tinted badge. Nothing to flag never does:
    /// it reads as plain muted words, so a badge always says something.
    var hasBadge: Bool {
        self != .neutral
    }

    /// The SF Symbol its badge leads with, so its color is never the only
    /// sign that something needs a look: a flag, as Settings' "Flag as
    /// unused after" calls it. The other badges have none.
    var symbol: String? {
        self == .flagged ? "flag.fill" : nil
    }

    var color: Color {
        switch self {
        case .active:
            .accentColor
        case .neutral:
            .secondary.opacity(0.6)
        case .flagged:
            .orange
        case .done:
            .green
        case .caution:
            .yellow
        }
    }
}
