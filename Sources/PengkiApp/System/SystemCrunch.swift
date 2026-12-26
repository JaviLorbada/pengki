import AudioToolbox
import Foundation

/// The crunches as macOS's own sound effects: at the alert volume, over
/// whatever else plays, and silent with "Play user interface sound effects"
/// off in System Settings. They are read and started off the main thread,
/// and macOS's sound server plays them, so none costs the ring a frame.
@MainActor
final class SystemCrunch: CrunchPlaying {
    /// Five bites of a crisp in turn, from the app's own `Sounds` folder, so
    /// the bites don't all sound the same. macOS reads them as the first one
    /// plays.
    private lazy var sounds = Task.detached(priority: .userInitiated) {
        (Bundle.main.urls(forResourcesWithExtension: "wav", subdirectory: "Sounds") ?? [])
            .compactMap { file -> SystemSoundID? in
                var sound = SystemSoundID()
                let status = unsafe AudioServicesCreateSystemSoundID(file as CFURL, &sound)
                return status == kAudioServicesNoError ? sound : nil
            }
    }

    private var plays = 0

    func play() {
        let sounds = self.sounds
        let turn = self.plays
        self.plays += 1
        Task.detached(priority: .userInitiated) {
            let takes = await sounds.value
            if !takes.isEmpty {
                AudioServicesPlaySystemSoundWithCompletion(takes[turn % takes.count], nil)
            }
        }
    }
}
