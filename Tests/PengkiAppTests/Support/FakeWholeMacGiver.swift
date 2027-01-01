import PengkiKit
@testable import PengkiApp

/// Hands the big things' model what looks through the Mac, or nothing, and
/// keeps the lines it was given for the record.
@MainActor
final class FakeWholeMacGiver: WholeMacGiving {
    let wholeMac: (any WholeMac)?
    private(set) var lines: [CleanedLine] = []

    init(_ mac: (any WholeMac)?) {
        self.wholeMac = mac
    }

    func write(_ lines: [CleanedLine]) {
        self.lines += lines
    }
}
