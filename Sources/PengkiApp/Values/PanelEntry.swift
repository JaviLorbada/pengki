import PengkiKit

/// What a row of the menu bar panel is about.
enum PanelEntry: Hashable, CaseIterable {
    /// A cache, less what `apart` lists of it.
    case cache(Family)
    /// An item only its own tool can delete, on a row of its own under its
    /// cache: it can't be put back, and the rest of the cache can.
    case apart(Item)

    static var allCases: [Self] {
        Family.allCases.flatMap { family in
            let cache = Self.cache(family)
            return [cache] + family.items.filter { !cache.items.contains($0) }.map(Self.apart)
        }
    }

    var family: Family {
        switch self {
        case let .cache(family):
            family
        case let .apart(item):
            item.family
        }
    }

    var items: [Item] {
        switch self {
        case let .cache(family):
            // Homebrew has nothing else, so it is the cache.
            let others = family.items.filter { !$0.cleanedByItsTool }
            return others.isEmpty ? family.items : others
        case let .apart(item):
            return [item]
        }
    }

    /// Whether the Trash can give it back, so the panel can tick it.
    var comesBack: Bool {
        !self.items.contains(where: \.cleanedByItsTool)
    }

    var name: String {
        switch self {
        case let .cache(family):
            family.name
        case let .apart(item):
            item.shortName
        }
    }

    /// The name and its detail, as VoiceOver reads them.
    var spokenName: String {
        switch self {
        case let .cache(family):
            family.name
        case let .apart(item):
            item.name
        }
    }

    /// Under the name: "without a runtime", since these aren't all the
    /// simulators there are.
    var detail: String? {
        guard case let .apart(item) = self, item.name.hasPrefix("\(item.shortName) ") else {
            return nil
        }

        return String(item.name.dropFirst(item.shortName.count + 1))
    }
}
