/// The record of what was cleaned as quitting sees it.
///
/// `ScanModel` conforms. `QuitModel` takes it.
@MainActor
protocol RecordWriting: AnyObject {
    /// Whether what a clean or a Put Back took is still being written down.
    var isWritingRecord: Bool { get }
}
