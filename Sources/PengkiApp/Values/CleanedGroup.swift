import PengkiKit

/// What the Cleaned screen counts together and gives one color: a cache, or
/// the big things that are in none.
enum CleanedGroup: Hashable, CaseIterable {
    case cache(Family)
    case largeThings

    /// In the order the legend has them.
    static let allCases = Family.allCases.map(Self.cache) + [.largeThings]

    /// - Parameter item: nil for a big thing that is in no item.
    init(_ item: Item?) {
        self = item.map { .cache($0.family) } ?? .largeThings
    }

    var name: String {
        switch self {
        case let .cache(family):
            family.name
        case .largeThings:
            "Other big things"
        }
    }
}
