import PengkiKit
@testable import PengkiApp

/// What was cleaned, as a test sets it.
@MainActor
final class FakeCleanedReading: CleanedReading {
    var history: CleanedHistory?
    var isUnreadable = false
    var unwritten = 0
    private(set) var refreshes = 0

    func refresh() async {
        self.refreshes += 1
    }
}
