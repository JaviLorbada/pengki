/// One big thing looked at right before a question about it, for the question
/// to say what would go.
public struct LargeThingCheck: Sendable, Equatable {
    /// What would go; nil when it can't, or when the look was stopped.
    public let contents: LargeThingContents?
    /// Why it can't go; nil when it can.
    public let protection: LargeThingProtection?
    /// Which file or folder was looked at.
    let id: FileID?

    init(contents: LargeThingContents, id: FileID) {
        self.contents = contents
        self.protection = nil
        self.id = id
    }

    init(protection: LargeThingProtection?) {
        self.contents = nil
        self.protection = protection
        self.id = nil
    }

    /// Whether to ask at all.
    public var canGo: Bool {
        self.contents != nil
    }
}
