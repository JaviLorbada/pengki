/// Dim text in a terminal, nothing otherwise.
public enum ReportStyle: Sendable, Equatable {
    case plain
    case terminal

    /// What starts dim text.
    var dim: String {
        self == .terminal ? "\u{1B}[2m" : ""
    }

    /// What ends it.
    var reset: String {
        self == .terminal ? "\u{1B}[0m" : ""
    }
}
