@testable import PengkiApp

/// The crunches as a test hears them: how often one played. The Mac stays
/// silent.
@MainActor
final class FakeCrunch: CrunchPlaying {
    private(set) var plays = 0
    func play() { self.plays += 1 }
}
