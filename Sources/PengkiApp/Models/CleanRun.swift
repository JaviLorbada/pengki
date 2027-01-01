import Observation
import PengkiKit

/// `CleaningModel`'s part for how far a clean is, and for quitting during
/// one. Only `CleaningModel` uses it.
@MainActor
@Observable
final class CleanRun {
    private enum Quit {
        case asked
        case afterItem
    }

    private(set) var progress: CleanProgress?
    private var quit: Quit?
    /// Whether the menu bar panel's clean runs, or the window has yet to draw its end.
    var isForPanel = false

    /// Whether the app quits once the clean ends, as far as anyone knows.
    var isQuitting: Bool {
        self.quit != nil
    }

    /// Whether the clean may start `item`; not once the app quits after the
    /// one before it.
    func starts(_ item: Item, number: Int = 1, of count: Int = 1) -> Bool {
        guard self.quit != .afterItem else {
            return false
        }

        self.progress = CleanProgress(item: item, number: number, count: count)
        return true
    }

    /// The clean is over, and its notice shown or not: the next one takes
    /// every item, should the app still be open.
    func ended() {
        self.progress = nil
        self.quit = nil
    }

    /// One already told to stop after its item still does.
    func quitAsked() {
        self.quit = self.quit ?? .asked
    }

    func stopAfterItem() {
        self.quit = .afterItem
    }

    func quitCancelled() {
        self.quit = nil
    }
}
