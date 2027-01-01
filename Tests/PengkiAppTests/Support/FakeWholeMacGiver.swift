import PengkiKit
@testable import PengkiApp

/// Hands the big things' model what looks through the Mac, or nothing, and
/// keeps the lines it was given for the record.
@MainActor
final class FakeWholeMacGiver: WholeMacGiving {
    let wholeMac: (any WholeMac)?
    private(set) var lines: [CleanedLine] = []
    private(set) var isWriting = false
    /// What it says is listed inside any folder.
    var listed = ListedInside()
    /// What each change that did something had measured again.
    private(set) var measuredAgain: [ListedInside] = []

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

    func listed(inside path: String) -> ListedInside {
        self.listed
    }

    func change(_ listed: ListedInside, with change: (any WholeMac) async -> Bool) async -> Bool {
        guard let wholeMac, await change(wholeMac) else {
            return false
        }

        self.measuredAgain.append(listed)
        return true
    }
}
