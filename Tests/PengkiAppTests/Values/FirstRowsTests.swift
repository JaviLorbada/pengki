import Testing
@testable import PengkiApp

@Suite("First rows")
struct FirstRowsTests {
    @Test
    func `the one asked for shows after the first ones, and isn't among the rest`() {
        let rows = FirstRows(Array(1...8), limit: 5) { $0 == 7 }
        #expect(rows.shown == [1, 2, 3, 4, 5, 7])
        #expect(rows.rest == [6, 8])
    }

    @Test
    func `one already among the first ones isn't listed twice, and without a limit all show`() {
        #expect(FirstRows(Array(1...8), limit: 5) { $0 == 2 }.shown == [1, 2, 3, 4, 5])
        #expect(FirstRows(Array(1...8), limit: nil) { $0 == 7 }.shown == Array(1...8))
        #expect(FirstRows([1, 2], limit: 5) { _ in false }.rest.isEmpty)
    }
}
