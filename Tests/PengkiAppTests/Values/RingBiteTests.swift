import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Ring bites")
struct RingBiteTests {
    @Test
    func `what is left fades as the clean goes, and is gone once it has taken the item`() {
        #expect(self.bite(eaten: 0).opacity == 1)
        #expect(self.bite(eaten: 0.5).opacity == 0.75)
        #expect(self.bite(eaten: 1).opacity == 0.5)
        #expect(self.bite(eaten: 2).opacity == 0)
    }

    private func bite(eaten: Double) -> RingBite {
        RingBite(item: .derivedData, start: 0, end: 0.25, eaten: eaten)
    }
}
