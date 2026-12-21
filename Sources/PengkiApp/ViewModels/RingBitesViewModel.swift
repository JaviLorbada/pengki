import Foundation
import Observation

/// What the ring's bites do beyond what they draw: each is felt as a tick
/// of the trackpad and, turned on in Settings, heard as a crunch.
@MainActor
@Observable
final class RingBitesViewModel {
    @ObservationIgnored private let trackpad: any TrackpadTicking
    @ObservationIgnored private let crunch: any CrunchPlaying
    private let preferences: Preferences
    /// When the last bite that was felt went in, in seconds.
    @ObservationIgnored private var lastFelt = -TimeInterval.infinity
    /// The least between two ticks: under the time between two chews, so
    /// each of those is felt, and over the time between the bites that catch
    /// up with a fast clean, which would buzz.
    @ObservationIgnored private let apart = 0.18

    /// Whether a bite crunches too; Settings' switch sets it. Turned on, it
    /// plays one, to hear what it is without cleaning anything.
    var crunches: Bool {
        get { self.preferences.bitesCrunch }
        set {
            self.preferences.bitesCrunch = newValue
            if newValue {
                self.crunch.play()
            }
        }
    }

    init(trackpad: any TrackpadTicking, crunch: any CrunchPlaying, preferences: Preferences) {
        self.trackpad = trackpad
        self.crunch = crunch
        self.preferences = preferences
    }

    /// A bite went in, in the frame drawn at `time`. It is felt and heard
    /// only in the window in front: a tick while the person works in another
    /// app would come from nowhere.
    func wentIn(at time: TimeInterval, isInFront: Bool) {
        guard isInFront, time - self.lastFelt >= self.apart else {
            return
        }

        self.lastFelt = time
        self.trackpad.tick()
        if self.crunches {
            self.crunch.play()
        }
    }
}
