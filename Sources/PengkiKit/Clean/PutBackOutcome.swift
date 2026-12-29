/// What a Put Back brought back, and what it couldn't.
public struct PutBackOutcome: Sendable, Equatable {
    public private(set) var restored: [String]
    public private(set) var failed: [String]
    /// Those of `failed` where something else stands right after the move:
    /// what came out of the Trash instead, or took the place just then.
    public private(set) var strays: [String]

    public init(restored: [String] = [], failed: [String] = [], strays: [String] = []) {
        self.restored = restored
        self.failed = failed
        self.strays = strays
    }

    public func adding(_ other: PutBackOutcome) -> PutBackOutcome {
        PutBackOutcome(
            restored: self.restored + other.restored,
            failed: self.failed + other.failed,
            strays: self.strays + other.strays,
        )
    }
}
