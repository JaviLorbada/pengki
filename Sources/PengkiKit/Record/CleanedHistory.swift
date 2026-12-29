public import Foundation

/// What the record says was cleaned, and how much of it couldn't be read, so
/// nobody takes a gap for "nothing cleaned".
public struct CleanedHistory: Sendable, Equatable {
    public let lines: [CleanedLine]
    /// Lines cut short or damaged: something was cleaned or put back, and
    /// nobody can tell what.
    public let broken: Int
    /// Lines a newer Pengki wrote, which this one can't read.
    public let newer: Int

    public init(lines: [CleanedLine], broken: Int = 0, newer: Int = 0) {
        self.lines = lines
        self.broken = broken
        self.newer = newer
    }

    init(_ entries: [CleanedEntry]) {
        self.init(
            lines: entries.compactMap(\.line),
            broken: entries.count { $0 == .broken },
            newer: entries.count { $0 == .newer },
        )
    }

    /// When its first line was written: what was cleaned before that, nobody
    /// knows. Nil while no line can be read.
    public var began: Date? {
        self.lines.map(\.date).min()
    }
}
