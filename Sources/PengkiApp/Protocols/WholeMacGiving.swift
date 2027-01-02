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

    /// What Pengki lists inside `path`, which goes along when that moves.
    func listed(inside path: String) -> ListedInside
    /// Lets `change` move something while no scan, clean or other removal has
    /// the rows, and then measures and lists again what is `listed`. False when
    /// one has them, and then `change` isn't called, or when it changed nothing.
    func change(_ listed: ListedInside, with change: (any WholeMac) async -> Bool) async -> Bool
}
