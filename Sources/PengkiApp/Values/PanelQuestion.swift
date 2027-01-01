import PengkiKit

/// Why Clean in the menu bar panel opens the window: it has to ask first.
enum PanelQuestion: Equatable {
    /// Xcode or Simulator is open, and may be using what goes.
    case appsOpen(Set<DeveloperApp>)
    /// A build folder kept for the git repository in it would go too.
    case keptFolder
    /// A package cache kept for the commits of a git worktree would go too.
    case keptCommits
    /// A package cache that couldn't be read whole would go too, and with it
    /// what commits of a git worktree it has.
    case keptUnread

    /// Said over the button, in place of where the rest goes.
    var line: String {
        switch self {
        case let .appsOpen(running):
            "\(StatusText.runningApps(running).dropLast()), so Clean asks first."
        case .keptFolder:
            "A folder holds a git repository, so Clean asks first."
        case .keptCommits:
            "A cache has a git worktree's commits, so Clean asks first."
        case .keptUnread:
            "A cache may have a git worktree's commits, so Clean asks first."
        }
    }
}
