import Foundation
import PengkiKit

/// A ticked folder Xcode didn't make, with what a search of it for git
/// repositories found, as the question tells of it.
struct CheckedFolder {
    let folder: UnrecognizedFolder
    let check: FolderCheck

    /// Which git repositories it is or holds.
    var repository: RepositoryFinding {
        self.check.repository
    }

    /// "Notes".
    var name: String {
        URL(fileURLWithPath: self.folder.path).lastPathComponent
    }

    /// Whether something else removed it since the scan.
    var isGone: Bool {
        self.check.isGone
    }

    /// Whether the clean leaves it, whatever the answer: it is gone, or
    /// Pengki couldn't read all of it, so it can't say what would go.
    var stays: Bool {
        self.repository == .unknown
    }

    /// Why it was left alone, when it stays. `place` is where it is, with a `~`.
    func skipped(at place: String) -> String {
        "Skipped \(place): Pengki can't read all of it, so it can't tell what would go."
    }

    /// What the notice says when it was gone.
    var goneLine: String {
        "\(self.name): already gone, so there was nothing to clean."
    }

    var isRepository: Bool {
        if case .found(itself: true, _) = self.repository {
            true
        } else {
            false
        }
    }

    /// Those deeper inside, by their paths below it.
    var repositoriesInside: [String] {
        if case let .found(_, inside) = self.repository {
            inside
        } else {
            []
        }
    }
}
