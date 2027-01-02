import Testing
@testable import PengkiApp

/// What a clean shows of its rows, and when.
@MainActor
@Suite("The changes to the rows of a clean")
struct RowChangesTests {
    private let shown = Shown()

    @Test
    func `the changes of quick items wait for the end, the starts first`() async {
        let changes = RowChanges(wait: .seconds(600))
        for item in ["npm", "pip"] {
            changes.starts { self.shown.lines.append("\(item) starts") }
            changes.ends { self.shown.lines.append("\(item) ends") }
        }
        #expect(self.shown.lines.isEmpty)

        await changes.showLast(atOnce: false)
        #expect(self.shown.lines == ["npm starts", "pip starts", "npm ends", "pip ends"])
    }

    @Test
    func `at once, the starts and the ends show in one turn`() async {
        let changes = RowChanges(wait: .seconds(600))
        changes.starts {
            self.shown.lines.append("npm starts")
            Task {
                self.shown.lines.append("another turn")
            }
        }
        changes.ends { self.shown.lines.append("npm ends") }

        await changes.showLast(atOnce: true)
        #expect(self.shown.lines == ["npm starts", "npm ends"])
    }

    @Test
    func `an item that takes long shows that it started`() async {
        let changes = RowChanges(wait: .zero)
        await withCheckedContinuation { started in
            changes.starts { started.resume() }
        }
    }

    @Test
    func `a change is shown once, and the next ones still are`() async {
        let changes = RowChanges(wait: .zero)
        await withCheckedContinuation { started in
            changes.starts {
                self.shown.lines.append("starts")
                started.resume()
            }
        }

        changes.ends { self.shown.lines.append("ends") }
        await changes.showLast(atOnce: false)
        await changes.showLast(atOnce: false)
        #expect(self.shown.lines == ["starts", "ends"])
    }

    @MainActor
    private final class Shown {
        var lines: [String] = []
    }
}
