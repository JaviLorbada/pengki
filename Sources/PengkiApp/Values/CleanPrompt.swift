import Foundation
import PengkiKit

/// The words of the questions asked before cleaning.
enum CleanPrompt {
    static func title(for pending: PendingClean, moveToTrash: Bool) -> String {
        let size = SizeText.of(kilobytes: pending.kilobytes)
        return switch pending.stage {
        case let .quitApps(apps):
            "Quit \(self.names(apps.map(\.rawValue)))?"
        case .confirm:
            if let folders = UnrecognizedNote(folders: pending.folders).subject {
                self.title(for: pending, size: size, folders: folders, moveToTrash: moveToTrash)
            } else if !pending.deletes(moveToTrash: moveToTrash) {
                "Clean \(size)?"
            } else if let archived = pending.archiveNote {
                "Delete \(SizeText.of(kilobytes: pending.kilobytes - archived.kilobytes)) for good, "
                    + "and move \(archived.subject) to the Trash?"
            } else {
                "Delete \(size) for good?"
            }
        }
    }

    /// The title when folders Xcode didn't make go too, or on their own:
    /// they have no size, since a scan doesn't measure them.
    private static func title(for pending: PendingClean, size: String, folders: String, moveToTrash: Bool) -> String {
        if pending.parts.isEmpty {
            "Move \(folders) to the Trash?"
        } else if moveToTrash {
            "Clean \(size) and \(folders)?"
        } else {
            "Delete \(size) for good, and move \(folders) to the Trash?"
        }
    }

    /// Quitting asks to save, and a clean that deletes for good asks once more.
    static var quitAction: QuestionAction {
        QuestionAction(title: "Quit and Clean", outcome: .canComeBack)
    }

    /// Why Xcode or Simulator has to quit first: what can't be cleaned while
    /// it is open.
    static func quitMessage(for pending: PendingClean) -> String {
        guard case let .quitApps(apps) = pending.stage else {
            return ""
        }

        let blocked = pending.takesWholeItems
            ? self.names(pending.items.filter(\.needsXcodeClosed).map(\.shortName))
            : self.capitalized(self.names(pending.blockedPartNames))
        return "\(blocked) can't be cleaned while \(self.names(apps.map(\.rawValue))) "
            + "\(apps.count == 1 ? "is" : "are") open. Xcode asks to save unsaved work before it quits."
    }

    /// "1 project", "2 projects", "3 parts" once a cache or the rest of
    /// DerivedData is among them; "2 folders" for an item's folders.
    static func partsSummary(_ parts: Set<ItemPart>, in item: Item) -> String {
        let noun = item != .derivedData ? "folder" : self.allProjects(parts) ? "project" : "part"
        return parts.count == 1 ? "1 \(noun)" : "\(parts.count) \(noun)s"
    }

    /// What the inspector's Clean takes: "2 projects, 3 GB", "1 folder" for
    /// one Xcode didn't make, which has no size, or both with an "and".
    static func tickedSummary(_ parts: Set<ItemPart>, kilobytes: Int64, folders: Int, in item: Item) -> String {
        let own = parts.isEmpty ? nil : "\(self.partsSummary(parts, in: item)), \(SizeText.of(kilobytes: kilobytes))"
        let others = folders == 0 ? nil : folders == 1 ? "1 folder" : "\(folders) folders"
        return [own, others].compactMap(\.self).joined(separator: ", and ")
    }

    /// The question about cleaning `parts` of `item`, worded ahead: by name
    /// up to three, by count past that, largest first.
    /// - Parameters:
    ///   - result: what the scan found for the item; the question names
    ///     nothing without it.
    ///   - xcodeOpen: whether Xcode is open, which may have the project open.
    ///   - now: how long ago a folder changed is told as of then.
    ///   - programs: the ones at work in such folders, by folder.
    ///   - tilde: writes a path with a `~` for the home.
    static func partsQuestion(
        _ parts: Set<ItemPart>,
        folders: [CheckedFolder] = [],
        of item: Item,
        in result: ItemResult?,
        xcodeOpen: Bool,
        now: Date = Date(),
        programs: [String: String] = [:],
        stage: PendingClean.Stage,
        tilde: (String) -> String = \.self,
    ) -> PendingClean {
        guard let result else {
            return PendingClean(items: [item], stage: stage, parts: parts, folders: folders)
        }

        let sorted = parts.sorted { a, b in
            let sizeA = result.kilobytes(of: a)
            let sizeB = result.kilobytes(of: b)
            return sizeA != sizeB ? sizeA > sizeB : a.sentenceName(in: result) < b.sentenceName(in: result)
        }
        let subject = self.partsSubject(sorted.filter { !result.holdsArchive($0) }, of: item, in: result)
        return PendingClean(
            items: [item],
            stage: stage,
            asked: [item: result],
            kilobytes: parts.reduce(0) { $0 + result.kilobytes(of: $1) },
            parts: parts,
            folders: folders,
            partsSubject: subject.text,
            partsPlural: subject.plural,
            blockedPartNames: sorted.filter { $0.needsXcodeClosed(in: item) }.map { $0.sentenceName(in: result) },
            xcodeOpen: item.xcodeBuildsInto && xcodeOpen,
            xcodeName: parts.count == 1 ? sorted[0].listName(in: result) : "",
            keptNote: KeptNote(sorted, of: result, tilde: tilde).text,
            recentNote: RecentNote(sorted, of: result, now: now, programs: programs).text,
            archiveNote: ArchiveNote(sorted, of: result),
        )
    }

    /// What the question calls `sorted`, the parts largest first, and
    /// whether that takes "go" rather than "goes".
    private static func partsSubject(
        _ sorted: [ItemPart],
        of item: Item,
        in result: ItemResult,
    ) -> (text: String, plural: Bool) {
        if item == .derivedData, self.allProjects(sorted) {
            let names = sorted.map { $0.listName(in: result) }
            let which = names.count <= 3 ? self.names(names) : "\(names.count) projects"
            return ("DerivedData for \(which)", false)
        }
        if sorted.count <= 3 {
            return (self.names(sorted.map { $0.sentenceName(in: result) }), sorted.count > 1)
        }
        // ".build folders", "build folders": what the item's folders are called.
        let folders = result.listedPaths.first.map { URL(fileURLWithPath: $0).lastPathComponent } ?? ""
        let text = item == .derivedData ? "\(sorted.count) parts of DerivedData" : "\(sorted.count) \(folders) folders"
        return (text, true)
    }

    /// Whether every part is a project's folder.
    private static func allProjects(_ parts: some Sequence<ItemPart>) -> Bool {
        parts.allSatisfy {
            if case .folder = $0 {
                true
            } else {
                false
            }
        }
    }

    /// "the compilation cache" at the start of a sentence or a line, where a
    /// folder keeps the name it has: "fix-login/.build".
    static func capitalized(_ text: String) -> String {
        text.hasPrefix("the ") ? "T\(text.dropFirst())" : text
    }

    /// "A", "A and B", "A, B and C".
    static func names(_ list: [String]) -> String {
        switch list.count {
        case 0:
            ""
        case 1:
            list[0]
        default:
            list.dropLast().joined(separator: ", ") + " and " + list[list.count - 1]
        }
    }
}
