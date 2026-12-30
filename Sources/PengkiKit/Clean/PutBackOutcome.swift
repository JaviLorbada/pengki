/// What a Put Back brought back, and what it couldn't.
public struct PutBackOutcome: Sendable, Equatable {
    public private(set) var restored: [String]
    public private(set) var failed: [String]
    /// Those of `failed` where something else stands right after the move:
    /// what came out of the Trash instead, or took the place just then.
    public private(set) var strays: [String]
    /// Those of `failed` still in the Trash, with something new in their
    /// place, which stays.
    public private(set) var replaced: [String]
    /// Those of `failed` no longer in the Trash: nothing can bring them back.
    public private(set) var missing: [String]

    public init(
        restored: [String] = [],
        failed: [String] = [],
        strays: [String] = [],
        replaced: [String] = [],
        missing: [String] = [],
    ) {
        self.restored = restored
        self.failed = failed
        self.strays = strays
        self.replaced = replaced
        self.missing = missing
    }

    public func adding(_ other: PutBackOutcome) -> PutBackOutcome {
        PutBackOutcome(
            restored: self.restored + other.restored,
            failed: self.failed + other.failed,
            strays: self.strays + other.strays,
            replaced: self.replaced + other.replaced,
            missing: self.missing + other.missing,
        )
    }
}
