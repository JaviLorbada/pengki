import Testing
@testable import PengkiKit

@Suite("Scan options")
struct ScanOptionsTests {
    @Test
    func `items run in the options' order, then those it leaves out, in their own order`() {
        let options = ScanOptions(concurrentItems: 4, concurrentFolders: 4, order: [.homebrew, .npmCache])
        let items: [Item] = [.derivedData, .npmCache, .homebrew, .toolCaches]

        #expect(options.ordered(items) == [.homebrew, .npmCache, .derivedData, .toolCaches])
    }

    @Test
    func `items the order names but the scan skips stay out`() {
        let options = ScanOptions(concurrentItems: 4, concurrentFolders: 4, order: [.homebrew, .npmCache])

        #expect(options.ordered([.npmCache, .toolCaches]) == [.npmCache, .toolCaches])
    }
}
