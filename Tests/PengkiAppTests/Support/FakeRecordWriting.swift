import Observation
@testable import PengkiApp

/// The record as quitting sees it, written once a test says so.
@MainActor
@Observable
final class FakeRecordWriting: RecordWriting {
    var isWritingRecord = false
}
