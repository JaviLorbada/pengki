import SwiftUI
import Testing
@testable import PengkiApp

@Suite("Bite chews")
struct BiteChewsTests {
    @Test
    func `a bite goes in at once, the next a chew after it`() {
        let chews = BiteChews().taking(1, at: 10)
        #expect(chews.times == [10])
        let next = chews.taking(2, at: 10.1).times[1]
        #expect(next > 10.2)
        #expect(next < 10.4)
        #expect(chews.taking(2, at: 20).times[1] == 20, "long after, at once")
    }

    @Test
    func `bites the clean got ahead by catch up within a moment`() {
        let chews = BiteChews().taking(20, at: 0)
        #expect(chews.times.count == 20)
        #expect(zip(chews.times, chews.times.dropFirst()).allSatisfy { $1 > $0 })
        #expect(chews.times[19] <= 0.6)
    }

    @Test
    func `fewer bites than it has changes nothing`() {
        #expect(BiteChews().taking(3, at: 0).taking(2, at: 5).times.count == 3)
    }

    @Test
    func `a bite counts once it has gone in, and moves until its chunk has gone`() {
        let chews = BiteChews().taking(2, at: 0)
        #expect(chews.done(at: 0.1) == 1)
        #expect(chews.done(at: 0.3) == 2)
        #expect(chews.moving(at: 0.3) == [1, 2])
        #expect(chews.moving(at: chews.settled) == [])
        #expect(chews.age(of: 2, at: 0.1) == nil, "not in yet")
    }

    @Test
    func `its chunk flies away, shrinking and fading, then is gone`() {
        let chews = BiteChews().taking(1, at: 0)
        let origin = CGPoint(x: 50, y: 50)
        let away = CGVector(dx: 1, dy: 0)
        let start = chews.flight(of: 1, at: 0, from: origin, away: away, spin: 1)
        #expect(start?.opacity == 1)
        #expect(start.map { origin.applying($0.transform) } == origin)
        let middle = chews.flight(of: 1, at: chews.flying / 2, from: origin, away: away, spin: 1)
        let moved = middle.map { origin.applying($0.transform) } ?? origin
        #expect(moved.x > 55)
        #expect((middle?.opacity ?? 1) < 1)
        #expect(chews.flight(of: 1, at: chews.flying, from: origin, away: away, spin: 1) == nil)
    }
}
