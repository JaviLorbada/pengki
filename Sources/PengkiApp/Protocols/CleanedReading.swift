import PengkiKit

/// What was cleaned, as the Cleaned screen reads it. `CleanedModel` conforms.
@MainActor
protocol CleanedReading: AnyObject {
    /// What the record says; nil until it is read, and while it can't be.
    var history: CleanedHistory? { get }
    /// Whether it couldn't be read, the last time it was tried.
    var isUnreadable: Bool { get }
    /// The cleans and Put Backs of this session that couldn't be written down.
    var unwritten: Int { get }
    /// Reads it again: another copy of Pengki can add to it too.
    func refresh() async
}
