import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Marked note")
struct MarkedNoteTests {
    private let rows = [
        ScanRow(.derivedData, .measured, kilobytes: 2_000_000),
        ScanRow(.homebrew, .measured, kilobytes: 1_000_000),
    ]

    @Test
    func `it counts and sums what the button takes`() {
        let size = SizeText.of(kilobytes: 3_000_000)
        let note = MarkedNote(self.rows, elsewhere: 0)
        #expect(note.text == "2 marked, \(size)")
        #expect(note.button == "Clean \(size)")
        #expect(MarkedNote([], elsewhere: 0).text == "Nothing marked")
        #expect(MarkedNote([], elsewhere: 0).button == "Clean marked")
    }

    @Test
    func `what is marked where the list doesn't show it is said apart, and never on the button`() {
        let size = SizeText.of(kilobytes: 3_000_000)
        let note = MarkedNote(self.rows, elsewhere: 4)
        #expect(note.text == "2 marked, \(size) · 4 in other caches")
        #expect(note.button == "Clean \(size)")
        #expect(MarkedNote([], elsewhere: 1).text == "Nothing marked · 1 in other caches")
        #expect(MarkedNote([], elsewhere: 1).button == "Clean marked")
    }

    @Test
    func `a narrow window says it in fewer words, and still what stays`() {
        #expect(MarkedNote(self.rows, elsewhere: 4).shortText == "2 marked · 4 elsewhere")
        #expect(MarkedNote([], elsewhere: 14).shortText == "None marked · 14 elsewhere")
        #expect(MarkedNote(self.rows, elsewhere: 0).shortText == MarkedNote(self.rows, elsewhere: 0).text)
        #expect(MarkedNote([], elsewhere: 0).shortText == "Nothing marked")
    }
}
