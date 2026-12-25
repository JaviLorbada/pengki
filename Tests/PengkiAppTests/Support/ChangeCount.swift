import Observation

/// How many times what `read` reads has changed since.
@MainActor
final class ChangeCount {
    private(set) var count = 0
    private let read: @MainActor () -> Void

    init(_ read: @escaping @MainActor () -> Void) {
        self.read = read
        self.track()
    }

    private func track() {
        withObservationTracking(self.read) {
            MainActor.assumeIsolated {
                self.count += 1
                self.track()
            }
        }
    }
}
