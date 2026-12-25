import Testing
@testable import PengkiApp

@Suite("Days unused")
struct DaysUnusedTests {
    @Test
    func `where a change is all the date says, it claims no more`() {
        #expect(DaysUnused(1, isUse: false).text == "1 day unchanged")
    }
}
