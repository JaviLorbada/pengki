import Foundation
import Observation

/// What the ring's bites do beyond what they draw: each is felt as a tick
/// of the trackpad.
@MainActor
@Observable
final class RingBitesViewModel {
    @ObservationIgnored private let trackpad: any TrackpadTicking
    /// When the last bite that was felt went in, in seconds.
    @ObservationIgnored private var lastFelt = -TimeInterval.infinity
    /// The least between two ticks: under the time between two chews, so
    /// each of those is felt, and over the time between the bites that catch
    /// up with a fast clean, which would buzz.
    @ObservationIgnored private let apart = 0.18

    init(trackpad: any TrackpadTicking) {
        self.trackpad = trackpad
    }

    /// A bite went in, in the frame drawn at `time`. It is felt only in the
    /// window in front: a tick while the person works in another app would
    /// come from nowhere.
    func wentIn(at time: TimeInterval, isInFront: Bool) {
        guard isInFront, time - self.lastFelt >= self.apart else {
            return
        }

        self.lastFelt = time
        self.trackpad.tick()
    }
}
