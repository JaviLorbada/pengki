import Testing
@testable import PengkiApp

@Suite("An alert's lines")
struct AlertLinesTests {
    @Test
    func `up to four lines show as they are, a blank line apart`() {
        let lines = AlertLines(["a", "b", "c", "d"])
        #expect(lines.text == "a\n\nb\n\nc\n\nd")
        #expect(!lines.isShortened)
    }
}
