import Testing
@testable import PengkiApp

@Suite("Status sentences")
struct StatusSentencesTests {
    @Test
    func `the last sentence goes first, whole, and the first one stays`() {
        #expect(StatusSentences("Scanned just now, 16 items. Xcode is open. Built from 506cc8c.").shorter == [
            "Scanned just now, 16 items. Xcode is open. Built from 506cc8c.",
            "Scanned just now, 16 items. Xcode is open.",
            "Scanned just now, 16 items.",
        ])
    }

    @Test
    func `a full stop in a size or a folder's name ends nothing`() {
        #expect(StatusSentences("3.3 GB in ~/.gradle. Pengki never removes these.").shorter.last
            == "3.3 GB in ~/.gradle.")
    }

    @Test
    func `one sentence is all there is, with a full stop or without`() {
        #expect(StatusSentences("Listing runtimes").shorter == ["Listing runtimes"])
        #expect(StatusSentences("Nothing to remove.").shorter == ["Nothing to remove."])
        #expect(StatusSentences("").shorter == [""])
    }
}
