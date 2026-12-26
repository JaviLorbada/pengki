import Foundation
import Observation
import PengkiKit

/// The folders in a custom DerivedData location that Xcode didn't clearly
/// make: the inspector's Not made by Xcode list, each to tick and clean on
/// its own, or to reveal in Finder.
@MainActor
@Observable
final class UnrecognizedFoldersViewModel {
    /// One folder, as the list shows it.
    struct Line: Identifiable {
        /// What ticking it cleans.
        let folder: UnrecognizedFolder
        let name: String
        /// Where it is, with a `~`.
        let place: String
        /// "Is a git repository"; nil when it isn't one.
        let note: String?
        /// Why it has no tick; nil when it can go.
        let kept: String?
        /// Whether the last scan listed it, and this one hasn't yet.
        let isFromLastScan: Bool

        /// The folder's whole path.
        var id: String {
            self.folder.path
        }
    }

    private let scan: any ScanResults
    private let marks: any Marking
    private let finder: any FileRevealing

    init(scan: any ScanResults, marks: any Marking, finder: any FileRevealing) {
        self.scan = scan
        self.marks = marks
        self.finder = finder
    }

    /// `item`'s folders by name, as Finder sorts them, once a scan listed
    /// them: this scan's, or the last one's while this one waits to reach it.
    func lines(of item: Item) -> [Line] {
        guard let row = self.row(of: item), row.wasMeasured || row.showsPrevious,
              let folders = row.shownResult?.unrecognized
        else {
            return []
        }

        return folders
            .map { folder in
                Line(
                    folder: folder,
                    name: URL(fileURLWithPath: folder.path).lastPathComponent,
                    place: self.scan.tilde(folder.path),
                    note: folder.isRepository ? "Is a git repository" : nil,
                    kept: folder.protection?.reason,
                    isFromLastScan: row.showsPrevious,
                )
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Whether the folder has a tick: this scan's, not the last one's, and
    /// never one Pengki never cleans.
    func showsTick(_ line: Line, of item: Item) -> Bool {
        guard line.kept == nil, let row = self.row(of: item) else {
            return false
        }

        return row.result != nil && [.measured, .cleaning].contains(row.state)
    }

    /// Ticks wait while a scan or a clean runs.
    var canTick: Bool {
        self.marks.canTickParts
    }

    func isMarked(_ line: Line, of item: Item) -> Bool {
        self.marks.markedFolders(of: item).contains(line.folder)
    }

    func setMarked(_ line: Line, of item: Item, _ isMarked: Bool) {
        self.marks.setMarked(line.folder, of: item, isMarked)
    }

    /// Space on a folder's line: ticks it, or unticks it, waiting, as its
    /// box does, while a scan or a clean runs. Reveals it when it has no box.
    func press(_ line: Line, of item: Item) {
        if self.showsTick(line, of: item) {
            self.marks.toggle(line.folder, of: item)
        } else {
            self.reveal(line)
        }
    }

    func reveal(_ line: Line) {
        self.finder.reveal(line.id)
    }

    private func row(of item: Item) -> ScanRow? {
        self.scan.tally.rows.first { $0.item == item }
    }
}
