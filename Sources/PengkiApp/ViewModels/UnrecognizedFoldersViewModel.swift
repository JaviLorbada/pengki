import Foundation
import Observation
import PengkiKit

/// The folders in a custom DerivedData location that Xcode didn't clearly
/// make: the inspector's Not made by Xcode list, each to reveal in Finder.
@MainActor
@Observable
final class UnrecognizedFoldersViewModel {
    /// One folder, as the list shows it.
    struct Line: Identifiable {
        /// The folder's whole path.
        let id: String
        let name: String
        /// Where it is, with a `~`.
        let place: String
        /// "Is a git repository"; nil when it isn't one.
        let note: String?
        /// Whether the last scan listed it, and this one hasn't yet.
        let isFromLastScan: Bool
    }

    private let scan: any ScanResults
    private let finder: any FileRevealing

    init(scan: any ScanResults, finder: any FileRevealing) {
        self.scan = scan
        self.finder = finder
    }

    /// `item`'s folders by name, as Finder sorts them, once a scan listed
    /// them: this scan's, or the last one's while this one waits to reach it.
    func lines(of item: Item) -> [Line] {
        guard let row = self.scan.tally.rows.first(where: { $0.item == item }), row.wasMeasured || row.showsPrevious,
              let folders = row.shownResult?.unrecognized
        else {
            return []
        }

        return folders
            .map { folder in
                Line(
                    id: folder.path,
                    name: URL(fileURLWithPath: folder.path).lastPathComponent,
                    place: self.scan.tilde(folder.path),
                    note: folder.isRepository ? "Is a git repository" : nil,
                    isFromLastScan: row.showsPrevious,
                )
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func reveal(_ line: Line) {
        self.finder.reveal(line.id)
    }
}
