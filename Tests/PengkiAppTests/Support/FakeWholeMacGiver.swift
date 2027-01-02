import PengkiKit
@testable import PengkiApp

/// Hands the big things' model what looks through the Mac, or nothing, and
/// keeps the lines it was given for the record.
@MainActor
final class FakeWholeMacGiver: WholeMacGiving {
    let wholeMac: (any WholeMac)?
    private(set) var lines: [CleanedLine] = []
    private(set) var isWriting = false

    init(_ mac: (any WholeMac)?) {
        self.wholeMac = mac
    }

    func write(after change: () async -> CleanedLine?) async {
        self.isWriting = true
        if let line = await change() {
            self.lines.append(line)
        }
        self.isWriting = false
    }
}
