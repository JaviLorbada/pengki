/// The big things a search found, the biggest first, and where it couldn't
/// look: it never stands for the whole Mac.
public struct LargeThings: Sendable, Equatable {
    /// None holds another, so their sizes add up.
    public let things: [LargeThing]
    public let missed: [MissedFolder]

    public init(things: [LargeThing], missed: [MissedFolder]) {
        self.things = things
        self.missed = missed
    }
}
