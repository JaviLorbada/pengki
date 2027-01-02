import PengkiKit

/// One thing that takes space, whatever screen it is on, or on none, for the
/// list of the biggest things: its name, how much it takes and when it was last
/// used, in the words its own screen uses.
struct BigThing: Identifiable, Equatable {
    /// Which one it is, and the screen that lists it, if one does.
    enum Place: Hashable {
        /// One of an item's parts, or the whole item when it has none.
        case item(Item, ItemPart?)
        case xcode(path: String)
        case runtime(id: String)
        case simulator(id: String)
        case worktree(path: String)
        case android(Screen, path: String)
        case agent(tool: String, AgentPart.Kind)
        /// One no other screen lists: a file, a folder, an app or what an app keeps.
        case found(path: String, LargeThingKind)

        /// Nil for one no other screen lists.
        var screen: Screen? {
            switch self {
            case let .item(item, _):
                .cache(item.family)
            case .xcode:
                .xcodeVersions
            case .runtime:
                .simulatorRuntimes
            case .simulator:
                .simulators
            case .worktree:
                .worktrees
            case let .android(screen, _):
                screen
            case let .agent(tool, _):
                .agentTool(tool)
            case .found:
                nil
            }
        }

        /// Its screen, or what it is when it has none.
        var title: String {
            if case let .found(_, kind) = self {
                return kind.title
            }
            return self.screen?.title ?? ""
        }

        /// Where Finder shows one that has no screen.
        var path: String? {
            if case let .found(path, _) = self {
                return path
            }
            return nil
        }
    }

    let place: Place
    let name: String
    /// What tells it from others with its name: its item, its runtime, its
    /// folder, or what removing a worktree would lose.
    var detail: String?
    /// Whether its size leaves out something in it.
    var leavesOut = false
    let kilobytes: Int64
    /// What removing it frees: its size, also for a folder Pengki keeps until
    /// someone ticks it, or nothing for a worktree with something to lose.
    let freedKilobytes: Int64
    /// When it was last used, as its screen says it: "144 days unused",
    /// "booted"; nil when nothing says.
    let lastUse: String?
    /// How recently that is; nil when nothing says.
    let recency: Recency?
    /// What its dot and its bar say: what they say on its own screen, which
    /// isn't always when it was last used. A cache's say its last use.
    let status: StatusColor
    /// Whether Pengki moved it to the Trash, from where it can come back.
    var isInTrash = false

    var id: Place {
        self.place
    }

    /// Whether something works in it now, or may.
    private var isBusy: Bool {
        self.recency == .inUse || self.recency == .justChanged
    }

    /// Whether it comes before `other`: what frees the most first, and
    /// anything busy after the rest, however big.
    func comes(before other: BigThing) -> Bool {
        guard self.isBusy == other.isBusy else {
            return other.isBusy
        }
        guard self.freedKilobytes == other.freedKilobytes else {
            return self.freedKilobytes > other.freedKilobytes
        }

        return self.kilobytes == other.kilobytes ? self.name < other.name : self.kilobytes > other.kilobytes
    }
}
