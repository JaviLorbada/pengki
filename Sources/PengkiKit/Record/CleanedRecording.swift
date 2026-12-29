/// Where the app and the tool write down what they cleaned.
public protocol CleanedRecording: Sendable {
    func add(_ lines: [CleanedLine]) async throws
}

extension CleanedFile: CleanedRecording {}
