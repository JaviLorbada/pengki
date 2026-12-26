import PengkiKit
import Testing
@testable import PengkiApp

@Suite("What a clean takes of a segment")
struct CleanShareTests {
    @Test
    func `parts take as much of the segment as of the item, and the whole takes it all`() {
        #expect(CleanShare(before: 200, taking: 50).portion(of: 0.4) == 0.1)
        #expect(CleanShare(before: 200, taking: 200).portion(of: 0.4) == 0.4)
    }

    @Test
    func `a small folder still takes a bite, and a small segment keeps some of itself`() {
        let folder = CleanShare(before: 40_000_000, taking: 1000)
        let bite = RingBite(item: .derivedData, start: 0, end: folder.portion(of: 0.4), eaten: 2, isPart: true)
        #expect(bite.taken(innerRatio: 0.75) == 1)
        #expect(bite.end > 0.03)
        #expect(folder.portion(of: 0.025) < 0.02)
    }
}
