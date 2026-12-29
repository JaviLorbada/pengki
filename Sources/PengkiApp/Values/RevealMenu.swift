import Foundation
import PengkiKit

/// What Reveal in Finder offers for an item in several folders: each one,
/// to reveal on its own, largest first where the scan measured them one by
/// one. A build folder goes by its project, as the inspector's list names
/// it; any other by its own name.
struct RevealMenu {
    /// One folder in the menu: "kite-1", over "~/w/kite-1/.build".
    struct Choice: Identifiable, Equatable {
        let path: String
        let name: String
        /// Where it is, with a `~`.
        let place: String

        var id: String {
            self.path
        }
    }

    let choices: [Choice]

    /// - Parameter tilde: writes a path with a `~` for the home.
    init(_ result: ItemResult, tilde: (String) -> String) {
        let sizes = result.folderKilobytes ?? [:]
        let names = result.item.cleansByFolder
            ? PartsListView.folderNames(result.paths, worktrees: result.worktrees)
            : [:]
        self.choices = result.paths
            .enumerated()
            // Ties keep the scan's order, which is the paths'.
            .sorted { first, second in
                let firstSize = sizes[first.element] ?? 0
                let secondSize = sizes[second.element] ?? 0
                return firstSize == secondSize ? first.offset < second.offset : firstSize > secondSize
            }
            .map { _, path in
                Choice(
                    path: path,
                    name: names[path] ?? URL(fileURLWithPath: path).lastPathComponent,
                    place: tilde(path),
                )
            }
    }
}
