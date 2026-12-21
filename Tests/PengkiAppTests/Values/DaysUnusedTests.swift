import Testing
@testable import PengkiApp

@Suite("Days unused")
struct DaysUnusedTests {
    @Test
    func `a flag counts the days something has gone unused`() {
        #expect(DaysUnused(144).text == "144 days unused")
        #expect(DaysUnused(1).text == "1 day unused")
    }

    @Test
    func `where a change is all the date says, it claims no more`() {
        #expect(DaysUnused(210, isUse: false).text == "210 days unchanged")
        #expect(DaysUnused(1, isUse: false).text == "1 day unchanged")
    }
}
