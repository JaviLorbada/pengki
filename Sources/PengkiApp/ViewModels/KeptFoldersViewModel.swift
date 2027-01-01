import Observation
import PengkiKit

/// The folders a scan kept because each holds a git repository, or the commits
/// of a git worktree: the warning under their item's row, and the inspector's
/// Kept list, where ticking one cleans it on its own.
@MainActor
@Observable
final class KeptFoldersViewModel {
    /// One kept folder, as the list shows it.
    struct Line: Identifiable {
        /// The folder.
        let id: String
        /// What ticking it cleans: the folder, or the rest of DerivedData it
        /// is in.
        let part: ItemPart
        /// The project it belongs to, "ferris", its own name, or the item's
        /// when it is the only cache.
        let name: String
        /// Where it is, with a `~`.
        let path: String
        let size: String
        /// "Holds a git repository, chart-kit".
        let reason: String
    }

    private let scan: any ScanResults
    private let marks: any Marking

    init(scan: any ScanResults, marks: any Marking) {
        self.scan = scan
        self.marks = marks
    }

    /// `item`'s kept folders once a scan measured them: this scan's, or the
    /// last one's while this one waits to reach it.
    func lines(of item: Item) -> [Line] {
        guard let row = self.row(of: item), row.showsLists,
              let result = row.shownResult, let kept = result.kept
        else {
            return []
        }

        let names = item.cleansByFolder
            ? PartsListView.folderNames(kept.map(\.path), worktrees: result.worktrees)
            : [:]
        return kept.map { folder in
            Line(
                id: folder.path,
                part: result.listed(.folder(folder.path)),
                name: ItemPart.folder(folder.path).name(in: result, folderNames: names),
                path: self.scan.tilde(folder.path),
                size: SizeText.of(kilobytes: folder.kilobytes),
                reason: folder.reason(tilde: self.scan.tilde),
            )
        }
    }

    /// What `item`'s row warns: "kite-1/.build has a git repository. Check
    /// it before you clean."; nil when it keeps none.
    func warning(for item: Item) -> String? {
        guard let row = self.row(of: item), row.showsLists,
              let result = row.shownResult, let kept = result.kept, let first = kept.first
        else {
            return nil
        }

        let what = first.worktrees == nil ? "a git repository" : "a git worktree's commits"
        let unsure = kept.count { $0.worktrees?.isEmpty == true }
        guard kept.count == 1 else {
            let have = switch unsure {
            case 0:
                "have"
            case kept.count:
                "may have"
            default:
                "have or may have"
            }
            return "\(kept.count) folders \(have) \(what). Check them before you clean."
        }

        let subject = result.subject(of: first)
        let (has, it) = subject.plural ? ("have", "them") : ("has", "it")
        return "\(subject.text) \(unsure == 1 ? "may have" : has) \(what). Check \(it) before you clean."
    }

    /// What to know under `item`'s list before cleaning one of them.
    func advice(for item: Item) -> String {
        let worktrees = (self.row(of: item)?.shownResult?.kept ?? []).compactMap(\.worktrees)
        guard worktrees.isEmpty else {
            let isHere = worktrees.contains { !$0.isEmpty }
            return "Git keeps a worktree's commits in the clone you made it from, "
                + "\(isHere ? "which is here, " : "")wherever the worktree is. Push them before you clean."
        }

        return "Your project's repository ignores a build folder, so it can't see a clone's edits or commits. "
            + "Check one before you clean it."
    }

    /// Whether `item`'s kept folders can be ticked: this scan's, not the last one's.
    func showsTicks(for item: Item) -> Bool {
        guard let row = self.row(of: item) else {
            return false
        }

        return row.result != nil && [.measured, .cleaning].contains(row.state)
    }

    /// Ticks wait while a scan or a clean runs.
    var canTick: Bool {
        self.marks.canTickParts
    }

    func isMarked(_ line: Line, of item: Item) -> Bool {
        self.marks.markedParts(of: item).contains(line.part)
    }

    func setMarked(_ line: Line, of item: Item, _ isMarked: Bool) {
        self.marks.setMarked(line.part, of: item, isMarked)
    }

    /// Ticks the folder, or unticks it: Space on its line. Waits, as its box
    /// does, while a scan or a clean runs.
    func toggle(_ line: Line, of item: Item) {
        self.marks.toggle(line.part, of: item)
    }

    private func row(of item: Item) -> ScanRow? {
        self.scan.tally.rows.first { $0.item == item }
    }
}
