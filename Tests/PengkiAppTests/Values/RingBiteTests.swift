import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Ring bites")
struct RingBiteTests {
    @Test
    func `a segment takes a bite for every stretch of rim, and at least one`() {
        #expect(self.bite(end: 0.005).count(innerRatio: 0.75) == 1)
        let quarter = self.bite(end: 0.25).count(innerRatio: 0.75)
        let half = self.bite(end: 0.5).count(innerRatio: 0.75)
        #expect(quarter > 3)
        #expect(abs(half - 2 * quarter) <= 1)
    }

    @Test
    func `the first bite goes in as the clean starts, the last once it has taken the item`() {
        let count = self.bite().count(innerRatio: 0.75)
        #expect(self.bite(eaten: 0).taken(innerRatio: 0.75) == 1)
        #expect(self.bite(eaten: 0.5).taken(innerRatio: 0.75) == 1 + (count - 1) / 2)
        #expect(self.bite(eaten: 2).taken(innerRatio: 0.75) == count)
    }

    @Test
    func `a segment of one bite takes it once the clean has taken the item, not as it starts`() {
        #expect(self.bite(end: 0.05).count(innerRatio: 0.75) == 1)
        #expect(self.bite(end: 0.05, eaten: 0).taken(innerRatio: 0.75) == 0)
        #expect(self.bite(end: 0.05, eaten: 0.9).taken(innerRatio: 0.75) == 0)
        #expect(self.bite(end: 0.05, eaten: 2).taken(innerRatio: 0.75) == 1)
    }

    @Test
    func `the last bite waits until the clean has taken the item, not just until its progress is full`() {
        // A cache that has grown since the scan is still being deleted then.
        let count = self.bite().count(innerRatio: 0.75)
        #expect(self.bite(eaten: 1).taken(innerRatio: 0.75) == count - 1)
        #expect(self.bite(eaten: 2).taken(innerRatio: 0.75) == count)
        #expect(self.bite(end: 0.05, eaten: 1).taken(innerRatio: 0.75) == 0)
        #expect(self.bite(end: 0.05, eaten: 2).taken(innerRatio: 0.75) == 1)
    }

    @Test
    func `with Reduce Motion, what is left fades as the clean goes, and is gone once it has taken the item`() {
        #expect(self.bite(eaten: 0).opacity == 1)
        #expect(self.bite(eaten: 0.5).opacity == 0.75)
        #expect(self.bite(eaten: 1).opacity == 0.5)
        #expect(self.bite(eaten: 2).opacity == 0)
    }

    private func bite(end: Double = 0.25, eaten: Double = 0) -> RingBite {
        RingBite(item: .derivedData, start: 0, end: end, eaten: eaten)
    }
}
