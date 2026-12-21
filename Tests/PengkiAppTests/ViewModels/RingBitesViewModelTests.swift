import Testing
@testable import PengkiApp

@MainActor
@Suite("Ring bites")
struct RingBitesViewModelTests {
    private let trackpad = FakeTrackpad()

    private var bites: RingBitesViewModel {
        RingBitesViewModel(trackpad: self.trackpad)
    }

    @Test
    func `each bite is felt as a tick`() {
        let bites = self.bites
        for time in BiteChews().taking(1, at: 10).taking(3, at: 10.1).times {
            bites.wentIn(at: time, isInFront: true)
        }
        #expect(self.trackpad.ticks == 3)
    }

    @Test
    func `bites that catch up with a fast clean tap a few times, not a buzz`() {
        let bites = self.bites
        let times = BiteChews().taking(20, at: 0).times
        for time in times {
            bites.wentIn(at: time, isInFront: true)
        }
        #expect(times.count == 20)
        #expect((2...4).contains(self.trackpad.ticks))
    }

    @Test
    func `several items bitten at once are felt as one tick`() {
        let bites = self.bites
        bites.wentIn(at: 5, isInFront: true)
        bites.wentIn(at: 5, isInFront: true)
        bites.wentIn(at: 5.05, isInFront: true)
        #expect(self.trackpad.ticks == 1)
    }

    @Test
    func `with another app or window in front, nothing is felt, then the next bite is`() {
        let bites = self.bites
        bites.wentIn(at: 5, isInFront: false)
        #expect(self.trackpad.ticks == 0)
        bites.wentIn(at: 5.1, isInFront: true)
        #expect(self.trackpad.ticks == 1)
    }
}
