/// What a clean has to show of its rows. Each change draws the whole window
/// again, and the bites stand still meanwhile. So the changes of items that go
/// quickly wait for each other, a moment at most, and are drawn together.
/// Only what is shown waits: the clean goes on.
@MainActor
final class RowChanges {
    private let wait: Duration
    private var starts: [() -> Void] = []
    private var ends: [() -> Void] = []
    private var timer: Task<Void, Never>?

    init(wait: Duration = .milliseconds(100)) {
        self.wait = wait
    }

    /// An item's clean starts, which `show` shows within a moment.
    func starts(_ show: @escaping () -> Void) {
        self.starts.append(show)
        self.showSoon()
    }

    /// An item's clean ended, which `show` shows within a moment.
    func ends(_ show: @escaping () -> Void) {
        self.ends.append(show)
        self.showSoon()
    }

    /// Shows what still waits, as the clean is over. The caller ends the clean
    /// in the same turn, for the window to draw both at once, before the bites
    /// move. The window's ring first has to draw each item as started, or it
    /// keeps the piece that the bites eat. With `atOnce` there is no such draw:
    /// the menu bar panel's ring keeps the place by itself.
    func showLast(atOnce: Bool) async {
        if !self.starts.isEmpty, !atOnce {
            self.showStarts()
            try? await Task.sleep(for: .milliseconds(20))
        }
        self.show()
    }

    private func showSoon() {
        guard self.timer == nil else {
            return
        }

        self.timer = Task {
            try? await Task.sleep(for: self.wait)
            if !Task.isCancelled {
                self.show()
            }
        }
    }

    private func show() {
        self.timer?.cancel()
        self.timer = nil
        self.showStarts()
        let ends = self.ends
        self.ends = []
        ends.forEach { $0() }
    }

    private func showStarts() {
        let starts = self.starts
        self.starts = []
        starts.forEach { $0() }
    }
}
