import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Quit question")
struct QuitPromptTests {
    private func message(_ number: Int, of count: Int) -> String {
        QuitPrompt(CleanProgress(item: .derivedData, number: number, count: count)).message
    }

    @Test
    func `it says how far the clean is, and what each answer leaves`() {
        #expect(self.message(2, of: 5) == """
        Pengki is cleaning Xcode DerivedData, 2 of 5.

        It can finish this one first, and leave the other 3 as they are. Quitting now can leave it partly \
        cleaned. The next scan shows what is left.
        """)
        #expect(self.message(1, of: 2).contains("leave the other as it is."))
    }

    @Test
    func `on the last item nothing is left out, and a clean of one gives no count`() {
        #expect(self.message(5, of: 5).contains("5 of 5.\n\nIt can finish first. Quitting"))
        #expect(self.message(1, of: 1).hasPrefix("Pengki is cleaning Xcode DerivedData.\n"))
    }
}
