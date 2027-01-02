import PengkiKit

/// Where the big things' model gets what looks through the Mac: a scan
/// starting can replace it, as the settings changed.
///
/// `ScanModel` conforms. `LargeThingsModel` takes it.
@MainActor
protocol WholeMacGiving: AnyObject {
    /// Nil without a home folder to scan.
    var wholeMac: (any WholeMac)? { get }

    /// Runs `change`, and writes down what went or came back, if anything
    /// did. A quit waits from the start.
    func write(after change: () async -> CleanedLine?) async
}
