import Foundation
import PengkiKit

/// A ticked folder Xcode didn't make, with what a search of it for git
/// repositories found, as the question tells of it.
struct CheckedFolder {
    let folder: UnrecognizedFolder
    let repository: RepositoryFinding

    /// "Notes".
    var name: String {
        URL(fileURLWithPath: self.folder.path).lastPathComponent
    }

    /// Whether the clean leaves it, whatever the answer: Pengki couldn't read
    /// all of it, so it can't say what would go.
    var stays: Bool {
        self.repository == .unknown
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
