import AudioToolbox
import Foundation

/// The crunches as macOS's own sound effects: at the alert volume, over
/// whatever else plays, and silent with "Play user interface sound effects"
/// off in System Settings. They are made and started off the main thread,
/// and macOS's sound server plays them, so none costs the ring a frame.
@MainActor
final class SystemCrunch: CrunchPlaying {
    /// A few takes in turn, so the bites don't all sound the same, made as
    /// the first one plays. macOS makes a sound effect from a file, and plays
    /// it without the file from then on. So the five files are left in the
    /// temp folder: each launch writes over them, and macOS can clear them.
    private lazy var sounds = Task.detached(priority: .userInitiated) {
        (0..<5).compactMap { take -> SystemSoundID? in
            let file = URL.temporaryDirectory.appending(path: "Pengki crunch \(take + 1).wav")
            var sound = SystemSoundID()
            guard (try? Crunch(take: take).wave.write(to: file, options: .atomic)) != nil,
                  unsafe AudioServicesCreateSystemSoundID(file as CFURL, &sound) == kAudioServicesNoError
            else {
                return nil
            }

            return sound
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
