import Foundation
import SwiftUI

/// When each of a segment's bites goes in, and how it moves. A bite goes in
/// as soon as the clean gets to it and a chew after the one before; when
/// the clean gets ahead by several, they all go in within a moment, so the
/// bites never hold the ring up once the clean ends. A bite cuts at once:
/// its chunk flies off as what is left jolts toward it, and its crumbs fall.
struct BiteChews {
    /// When each bite went in, first to last, in seconds.
    private(set) var times: [TimeInterval] = []
    /// How long a chunk flies.
    let flying = 0.32
    /// How long a bite moves, until its last crumb has fallen.
    private let moves = 0.9
    /// Between two chews.
    private let pause = 0.26
    /// The longest the bites the clean has got ahead by take to go in.
    private let catchUp = 0.6
    private let jolting = 0.2
    /// How long a chunk takes to lose the ring's full width.
    private let thinning = 0.12

    /// When everything has stopped moving.
    var settled: TimeInterval {
        (self.times.last ?? -.infinity) + self.moves
    }

    /// Whether a bite still moves at `now`, or has yet to go in.
    func isMoving(at now: TimeInterval) -> Bool {
        now < self.settled
    }

    /// With bites up to `count` going in from `now`. The ones that haven't
    /// gone in yet wait with the new ones, so however often the clean says
    /// how far it has got, the last goes in within a moment of it. None
    /// waits longer than it was going to: a frame drawn a moment ahead may
    /// show it already.
    func taking(_ count: Int, at now: TimeInterval) -> BiteChews {
        guard count > self.times.count else {
            return self
        }

        let done = self.done(at: now)
        let pause = min(self.pause, self.catchUp / Double(count - done))
        var chews = self
        chews.times = Array(self.times.prefix(done))
        for bite in done..<count {
            let next = max(now, (chews.times.last ?? -.infinity) + pause)
            chews.times.append(bite < self.times.count ? min(self.times[bite], next) : next)
        }
        return chews
    }

    /// The time to draw at: the timeline's `now` while something moves, and
    /// when everything has settled once it stopped. A stopped timeline keeps
    /// its last frame's time, when the last chunk may still have been flying.
    func drawing(at now: TimeInterval, isMoving: Bool) -> TimeInterval {
        isMoving ? now : max(now, self.settled)
    }

    /// The bites that have gone in by `now`.
    func done(at now: TimeInterval) -> Int {
        self.times.count { $0 <= now }
    }

    /// How long ago bite `bite`, counted from 1, went in, nil if it hasn't yet.
    func age(of bite: Int, at now: TimeInterval) -> TimeInterval? {
        guard bite >= 1, bite <= self.times.count, self.times[bite - 1] <= now else {
            return nil
        }

        return now - self.times[bite - 1]
    }

    /// The bites still moving at `now`, counted from 1.
    func moving(at now: TimeInterval) -> [Int] {
        self.times.indices.filter { now >= self.times[$0] && now < self.times[$0] + self.moves }.map { $0 + 1 }
    }

    /// Where bite `bite`'s chunk is at `now`, from `origin` where it was torn
    /// off, flying `away`, turning the way `spin` says and shrinking as it
    /// fades; nil once it has gone.
    func flight(
        of bite: Int,
        at now: TimeInterval,
        from origin: CGPoint,
        away direction: CGVector,
        spin: Double,
    ) -> (transform: CGAffineTransform, opacity: Double)? {
        guard let age = self.age(of: bite, at: now), age < self.flying else {
            return nil
        }

        let progress = age / self.flying
        let eased = 1 - (1 - progress) * (1 - progress)
        let scale = 1 - 0.45 * eased
        let transform = CGAffineTransform(translationX: -origin.x, y: -origin.y)
            .concatenating(CGAffineTransform(scaleX: scale, y: scale))
            .concatenating(CGAffineTransform(rotationAngle: spin * 0.6 * eased))
            .concatenating(CGAffineTransform(
                translationX: origin.x + direction.dx * 18 * eased,
                y: origin.y + direction.dy * 18 * eased - 4 * eased,
            ))
        return (transform: transform, opacity: 1 - progress * progress)
    }

    /// How much of the ring's full width bite `bite`'s chunk still has over
    /// its own at `now`: all of it as it tears off, as what it was part of
    /// was drawn, then less and less, so it doesn't turn thin at once.
    func fullness(of bite: Int, at now: TimeInterval) -> Double {
        guard let age = self.age(of: bite, at: now) else {
            return 1
        }

        let progress = min(1, age / self.thinning)
        return 1 - progress * progress * (3 - 2 * progress)
    }

    /// How far what is left has jolted at `now` toward the latest bite,
    /// pulled `toward` it as its chunk tears off. When bites come faster than
    /// it settles, the strongest pull holds, or it would jump back at each.
    func jolt(at now: TimeInterval, toward direction: CGVector) -> CGSize {
        let pull = self.moving(at: now)
            .compactMap { self.age(of: $0, at: now) }
            .filter { $0 < self.jolting }
            .map { 1.4 * sin(.pi * $0 / self.jolting) }
            .max() ?? 0
        return CGSize(width: direction.dx * pull, height: direction.dy * pull)
    }
}

extension BiteChews {
    /// As `bite` comes on screen. A ring that was there already takes its
    /// bites from the first, even when the clean has finished with the item
    /// at once. A ring that comes on screen with it, back from another screen
    /// or from the blocks, has the bites already taken long gone in, and only
    /// the ones after them move.
    init(_ bite: RingBite, innerRatio: Double, ringWasThere: Bool) {
        self.init(alreadyIn: ringWasThere ? 0 : bite.taken(innerRatio: innerRatio))
    }

    /// With the first `count` bites long gone in, so they don't move.
    init(alreadyIn count: Int) {
        self.init(times: Array(repeating: -.infinity, count: count))
    }
}
