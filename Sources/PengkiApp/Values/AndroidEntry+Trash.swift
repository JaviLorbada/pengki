import Foundation
import PengkiKit

/// What a folder in `~/.gradle`, or an emulator, is called in the question
/// before it goes to the Trash, and what comes after.
extension AndroidEntry {
    private var folder: String {
        URL(fileURLWithPath: self.path).lastPathComponent
    }

    /// Whether it can go to the Trash from its screen. The rest only shows.
    var goesToTrash: Bool {
        self.kind == .emulator || self.kind == .gradleCache
    }

    /// "Gradle's caches folder" or "the Pixel 8 emulator", inside a sentence.
    var trashName: String {
        self.kind == .emulator ? "the \(self.title) emulator" : "Gradle's \(self.folder) folder"
    }

    /// Whether a build can make it again before it is put back.
    var isMadeAgain: Bool {
        ![.notMadeAgain, .personalData].contains(self.afterTrash)
    }

    /// What it costs to get back what it held.
    var afterTrash: CleanQuestionLine.Kind {
        guard self.kind != .emulator else {
            return .personalData
        }

        return switch self.folder {
        case "caches",
             "wrapper",
             "jdks",
             "nodejs",
             "yarn":
            .download
        case "daemon",
             "native",
             "build-scan-data",
             "kotlin-profile",
             "notifications",
             "workers":
            .nothing
        case "init.d",
             "develocity",
             "enterprise":
            .notMadeAgain
        default:
            .unknown
        }
    }

    /// What the person could miss, beyond what `afterTrash` says.
    var trashCaution: String? {
        switch self.folder {
        case "jdks":
            "Only a project set up to download its JDK gets it back. Any other needs one you install."
        case "init.d":
            "Every build runs the scripts in it, yours or your team's."
        case "develocity",
             "enterprise":
            "It can hold your access key for Build Scans. Without it, you sign in again."
        default:
            self.afterTrash == .unknown
                ? "\(ProductInfo.name) can't tell what made this folder, or whether anything makes it again."
                : nil
        }
    }
}
