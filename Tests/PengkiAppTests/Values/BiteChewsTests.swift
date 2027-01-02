import PengkiKit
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
    func `bites a clean gets to a tenth of a second apart catch up within a moment of the last`() {
        var chews = BiteChews()
        for bite in 1...15 {
            let now = Double(bite - 1) / 10
            let before = chews.times.filter { $0 <= now }
            chews = chews.taking(bite, at: now)
            #expect(Array(chews.times.prefix(before.count)) == before, "a bite that went in stays in")
        }
        #expect(chews.times.count == 15)
        #expect(chews.times.enumerated().allSatisfy { $1 >= Double($0) / 10 }, "none before the clean gets to it")
        #expect(zip(chews.times, chews.times.dropFirst()).allSatisfy { $1 > $0 })
        #expect(chews.times[14] <= 1.4 + 0.6)
    }

    @Test
    func `a bite waiting goes in no later than it was going to`() {
        let chews = BiteChews().taking(10, at: 0)
        let more = chews.taking(11, at: 0.3)
        #expect(more.times.count == 11)
        #expect(zip(chews.times, more.times).allSatisfy { $1 <= $0 })
        #expect(zip(more.times, more.times.dropFirst()).allSatisfy { $1 > $0 })
    }

    @Test
    func `fewer bites than it has changes nothing`() {
        let chews = BiteChews().taking(3, at: 0)
        #expect(chews.isMoving(at: 0.1))
        let fewer = chews.taking(2, at: 5)
        #expect(fewer.times.count == 3)
        #expect(!fewer.isMoving(at: 5), "it would redraw for good, as nothing new settles")
    }

    @Test
    func `a ring that comes back keeps the bites already taken still, and moves for the next`() {
        let bite = RingBite(item: .derivedData, start: 0, end: 0.25, eaten: 0.5)
        let taken = bite.taken(innerRatio: 0.75)
        let chews = BiteChews(bite, innerRatio: 0.75, ringWasThere: false).taking(taken, at: 10)
        #expect(taken > 1)
        #expect(chews.done(at: 10) == taken)
        #expect(chews.moving(at: 10) == [])
        #expect(chews.settled < 10)
        #expect(chews.taking(taken + 1, at: 10).moving(at: 10) == [taken + 1])
    }

    @Test
    func `a ring that was there takes every bite, even of an item gone at once`() {
        let bite = RingBite(item: .derivedData, start: 0, end: 0.25, eaten: 2)
        let chews = BiteChews(bite, innerRatio: 0.75, ringWasThere: true)
        #expect(chews.done(at: 10) == 0)
        #expect(chews.taking(bite.taken(innerRatio: 0.75), at: 10).moving(at: 10) == [1])
    }

    @Test
    func `the last bite waits until the item is gone, then goes in within a moment`() {
        let full = RingBite(item: .derivedData, start: 0, end: 0.25, eaten: 1)
        let count = full.count(innerRatio: 0.75)
        let chews = BiteChews().taking(full.taken(innerRatio: 0.75), at: 0)
        #expect(chews.done(at: 5) == count - 1, "the progress is full, the item not gone")
        let gone = full.eating(2).taken(innerRatio: 0.75)
        let soon = chews.taking(gone, at: 0.1)
        #expect(soon.times.count == count)
        #expect(Array(soon.times.prefix(count - 1)) == chews.times, "the others don't move")
        #expect((soon.times.last ?? 0) > (chews.times.last ?? 0))
        #expect((soon.times.last ?? 1) <= 0.1 + 0.6)
        #expect(chews.taking(gone, at: 5).times.last == 5, "long after, at once")
    }

    @Test
    func `a bite counts once it has gone in, and moves until its crumbs have fallen`() {
        let chews = BiteChews().taking(2, at: 0)
        #expect(chews.done(at: 0.1) == 1)
        #expect(chews.done(at: 0.5) == 2)
        #expect(chews.moving(at: 0.5) == [1, 2])
        #expect(chews.moving(at: chews.settled) == [])
        #expect(chews.age(of: 2, at: 0.1) == nil, "not in yet")
    }

    @Test
    func `once still, no chunk is left where the last frame caught it`() {
        let chews = BiteChews().taking(2, at: 0)
        #expect(chews.moving(at: chews.drawing(at: 0.3, isMoving: true)) == [1, 2])
        let still = chews.drawing(at: 0.3, isMoving: false)
        #expect(chews.moving(at: still) == [])
        #expect(chews.done(at: still) == 2)
        #expect(BiteChews().drawing(at: 0.3, isMoving: false) == 0.3, "nothing taken yet")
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

    @Test
    func `what is left jolts toward the bite, then settles`() {
        let chews = BiteChews().taking(1, at: 0)
        let away = CGVector(dx: 0, dy: -1)
        #expect(chews.jolt(at: 0, toward: away) == .zero)
        #expect(chews.jolt(at: 0.1, toward: away).height < -0.5)
        #expect(chews.jolt(at: 1, toward: away) == .zero)
    }

    @Test
    func `bites close together never let what is left jump back`() {
        let chews = BiteChews().taking(13, at: 0)
        let away = CGVector(dx: 1, dy: 0)
        let pulls = (0...120).map { chews.jolt(at: Double($0) / 120, toward: away).width }
        #expect(zip(pulls, pulls.dropFirst()).allSatisfy { abs($1 - $0) < 0.2 })
        #expect((pulls.max() ?? 0) <= 1.4, "no further than with one bite")
        #expect(pulls.last == 0)
    }

    @Test
    func `a chunk is as wide as the ring when it tears off, then thins little by little`() {
        let chews = BiteChews().taking(1, at: 0)
        let widths = (0...24).map { chews.fullness(of: 1, at: Double($0) / 120) }
        #expect(widths.first == 1)
        #expect(widths.last == 0)
        #expect(zip(widths, widths.dropFirst()).allSatisfy { $1 <= $0 && $0 - $1 < 0.15 })
    }
}
