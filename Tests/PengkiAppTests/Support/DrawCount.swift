/// Counts what a Canvas draws. Not observed, or counting would draw again.
@MainActor
final class DrawCount {
    private(set) var count = 0

    func add() {
        self.count += 1
    }
}
