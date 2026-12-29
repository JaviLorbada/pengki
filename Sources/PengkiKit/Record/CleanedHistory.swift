/// What the record says was cleaned, and how much of it couldn't be read, so
/// nobody takes a gap for "nothing cleaned".
public struct CleanedHistory: Sendable, Equatable {
    public let lines: [CleanedLine]
    /// Lines cut short or damaged: something was cleaned or put back, and
    /// nobody can tell what.
    public let broken: Int
    /// Lines a newer Pengki wrote, which this one can't read.
    public let newer: Int

    init(_ entries: [CleanedEntry]) {
        self.lines = entries.compactMap(\.line)
        self.broken = entries.count { $0 == .broken }
        self.newer = entries.count { $0 == .newer }
    }
}
