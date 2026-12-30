import Observation
@testable import PengkiApp

/// A clean as quitting sees it, which a test moves on and ends.
@MainActor
@Observable
final class FakeCleanStopping: CleanStopping {
    enum Asked {
        case quit
        case stop
        case goOn
    }

    var isCleaning: Bool
    var progress: CleanProgress?
    private(set) var asked: [Asked] = []

    init(_ progress: CleanProgress? = nil, isCleaning: Bool = true) {
        self.progress = progress
        self.isCleaning = isCleaning
    }

    func end() {
        self.progress = nil
        self.isCleaning = false
    }

    func quitAsked() {
        self.asked.append(.quit)
    }

    func stopAfterItem() {
        self.asked.append(.stop)
    }

    func quitCancelled() {
        self.asked.append(.goOn)
    }
}
