import Testing
@testable import PengkiApp

@Suite("Row move")
struct RowMoveTests {
    private struct Row: Identifiable, Equatable {
        let id: String
    }

    private let rows = ["a", "b", "c"].map(Row.init)

    @Test
    func `Down and Up land on the row below and the row above`() {
        #expect(RowMove.down.row(in: self.rows, from: "a") == self.rows[1])
        #expect(RowMove.down.row(in: self.rows, from: "b") == self.rows[2])
        #expect(RowMove.up.row(in: self.rows, from: "c") == self.rows[1])
        #expect(RowMove.up.row(in: self.rows, from: "b") == self.rows[0])
    }

    @Test
    func `the first and last rows stay put rather than wrapping round`() {
        #expect(RowMove.up.row(in: self.rows, from: "a") == self.rows[0])
        #expect(RowMove.down.row(in: self.rows, from: "c") == self.rows[2])
    }

    @Test
    func `with none selected, Down lands on the first row and Up on the last`() {
        #expect(RowMove.down.row(in: self.rows, from: nil) == self.rows[0])
        #expect(RowMove.up.row(in: self.rows, from: nil) == self.rows[2])
        #expect(RowMove.down.row(in: self.rows, from: "gone") == self.rows[0])
        #expect(RowMove.down.row(in: [Row](), from: nil) == nil)
    }
}
