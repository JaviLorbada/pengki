public import Foundation

/// What one big thing moved to the Trash, or put back, adds to the record: how
/// much, never which one.
extension CleanOutcome.Removed {
    /// - Parameter now: when it went, if it doesn't say.
    public func largeThingLine(by source: CleanedLine.Source, at now: Date) -> CleanedLine {
        CleanedLine(
            date: self.date ?? now,
            item: nil,
            kilobytes: self.kilobytes,
            atLeast: self.atLeast,
            to: .trash,
            by: source,
        )
    }

    /// - Parameter now: when it came back.
    public func largeThingPutBackLine(by source: CleanedLine.Source, at now: Date) -> CleanedLine {
        CleanedLine(
            date: now,
            putBack: self.date ?? now,
            item: nil,
            kilobytes: self.kilobytes,
            atLeast: self.atLeast,
            to: .trash,
            by: source,
        )
    }
}
