@testable import PengkiApp

/// Hands the big things' model what looks through the Mac, or nothing.
@MainActor
final class FakeWholeMacGiver: WholeMacGiving {
    let wholeMac: (any WholeMac)?

    init(_ mac: (any WholeMac)?) {
        self.wholeMac = mac
    }
}
