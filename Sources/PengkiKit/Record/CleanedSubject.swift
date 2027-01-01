/// What a line of the record is of, as the file has it under `item`: an item's
/// name, or the word for a big thing that is in none. A Pengki from before the
/// big things takes that word for a newer one's, not for a damaged line.
enum CleanedSubject: Codable, Equatable {
    case item(Item)
    case largeThing

    private static let largeThingName = "large-thing"

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        self = try container.decode(String.self) == Self.largeThingName
            ? .largeThing
            : .item(container.decode(Item.self))
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case let .item(item):
            try container.encode(item)
        case .largeThing:
            try container.encode(Self.largeThingName)
        }
    }
}
