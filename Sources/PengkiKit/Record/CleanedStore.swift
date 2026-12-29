/// The record of what was cleaned, to write and to read.
public protocol CleanedStore: CleanedRecording {
    func load() async throws -> CleanedHistory
}

extension CleanedFile: CleanedStore {}
