import PengkiKit

/// What looks for the big things no screen lists: the kit's `Engine`, as
/// `LargeThingsModel` sees it. Its tests hand it a fake that never touches
/// the disk.
protocol WholeMac: Sendable {
    /// The big things beside the folders `listed`, resolved; nil when the
    /// task was cancelled.
    func largeThings(besides listed: Set<String>) async -> LargeThings?
}

extension Engine: WholeMac {}
