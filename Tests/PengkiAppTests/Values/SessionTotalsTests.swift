import Testing
@testable import PengkiApp

@Suite("Session totals")
struct SessionTotalsTests {
    private let totals = SessionTotals().adding(64, inTrash: true).adding(8, inTrash: false)

    @Test
    func `counts the Trash apart from what was deleted for good`() {
        #expect(self.totals == SessionTotals(trashedKilobytes: 64, deletedKilobytes: 8))
    }

    @Test
    func `what comes back leaves the Trash's total, which never goes under zero`() {
        #expect(self.totals.puttingBack(24) == SessionTotals(trashedKilobytes: 40, deletedKilobytes: 8))
        #expect(self.totals.puttingBack(100) == SessionTotals(trashedKilobytes: 0, deletedKilobytes: 8))
    }
}
