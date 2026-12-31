import PengkiKit

/// Everything the question before a clean says, worded ahead for its sheet:
/// how much goes and whether it can be put back, one line for each cost with
/// what goes under it, and what needs care.
struct CleanQuestion {
    let title: String
    /// "It goes to the Trash, so you can put it back."
    let destination: String
    /// The dearest first, one for each cost.
    let lines: [CleanQuestionLine]
    /// A git repository that goes too, an Xcode archive, a folder that just
    /// changed, a project open in Xcode: a sentence each.
    let cautions: [String]
    /// Whether yes deletes for good, rather than moves to the Trash.
    let deletes: Bool
    /// Whether some of it can't be put back, which a development build adds
    /// its note to.
    let takesForGood: Bool

    /// Clean stays the main button when simulators or Homebrew's old versions
    /// go with the rest: the sheet says that those can't be put back.
    var action: QuestionAction {
        self.deletes
            ? QuestionAction(title: "Delete", outcome: .goneForGood)
            : QuestionAction(title: "Clean", outcome: .canComeBack)
    }

    init(_ pending: PendingClean, moveToTrash: Bool) {
        let folders = UnrecognizedNote(folders: pending.folders)
        self.title = CleanPrompt.title(for: pending, moveToTrash: moveToTrash)
        self.deletes = pending.deletes(moveToTrash: moveToTrash)
        self.takesForGood = pending.takesForGood(moveToTrash: moveToTrash)
        self.destination = Self.destination(of: pending, folders: folders, moveToTrash: moveToTrash)
        self.lines = Self.lines(for: pending, folders: folders, moveToTrash: moveToTrash)
        let notes = [pending.archiveNote?.caution ?? "", pending.recentNote, pending.keptNote].filter { !$0.isEmpty }
        self.cautions = folders.cautions + notes + (Self.xcodeNote(for: pending).map { [$0] } ?? [])
    }

    private static func destination(
        of pending: PendingClean,
        folders: UnrecognizedNote,
        moveToTrash: Bool,
    ) -> String {
        if pending.deletes(moveToTrash: moveToTrash) {
            // Folders Xcode didn't make, or with an archive, go to the Trash
            // whatever the toggle says.
            return (folders.subject ?? pending.archiveNote?.subject)
                .map { "\($0) can be put back. The rest can't." } ?? "None of it can be put back."
        }
        let byTool = pending.takesWholeItems ? pending.items.filter(\.cleanedByItsTool) : []
        let simulators = byTool.contains(.simulators)
        let homebrew = byTool.contains(.homebrew)
        if !byTool.isEmpty, byTool.count == pending.items.count {
            return simulators && homebrew
                ? "Xcode and Homebrew remove these themselves."
                : simulators ? "Xcode removes these itself." : "Homebrew removes these itself."
        }
        return switch (simulators, homebrew) {
        case (false, false):
            "It goes to the Trash, so you can put it back."
        case (true, false):
            "It goes to the Trash, except the simulators."
        case (false, true):
            "It goes to the Trash, except Homebrew's part."
        case (true, true):
            "It goes to the Trash, except the simulators and Homebrew's part."
        }
    }

    private static func lines(
        for pending: PendingClean,
        folders: UnrecognizedNote,
        moveToTrash: Bool,
    ) -> [CleanQuestionLine] {
        guard pending.takesWholeItems else {
            return [self.partsLine(for: pending, moveToTrash: moveToTrash), pending.archiveNote?.line, folders.line]
                .compactMap(\.self)
        }

        let kinds = Dictionary(grouping: pending.items) { CleanQuestionLine.Kind($0, moveToTrash: moveToTrash) }
        return CleanQuestionLine.Kind.allCases.compactMap { kind in
            kinds[kind].map { self.line(kind, for: $0, in: pending) }
        }
    }

    /// The items that share a cost, largest first: by name up to three, and
    /// past that two and how many more.
    private static func line(_ kind: CleanQuestionLine.Kind, for items: [Item], in pending: PendingClean)
        -> CleanQuestionLine
    {
        let sizes = items.map { (item: $0, kilobytes: pending.asked[$0]?.kilobytes ?? 0) }
        let sorted = sizes.sorted {
            $0.kilobytes != $1.kilobytes ? $0.kilobytes > $1.kilobytes : $0.item.shortName < $1.item.shortName
        }
        let shown = sorted.count > 3 ? 2 : sorted.count
        let names = sorted.prefix(shown).enumerated().map { $1.item.questionName(leads: $0 == 0) }
        let more = shown < sorted.count ? ["\(sorted.count - shown) more"] : []
        return CleanQuestionLine(
            kind: kind,
            names: CleanPrompt.names(names + more),
            size: SizeText.of(kilobytes: sizes.reduce(0) { $0 + $1.kilobytes }),
        )
    }

    /// What was ticked in one item, which has one cost, but the folders with
    /// an archive.
    private static func partsLine(for pending: PendingClean, moveToTrash: Bool) -> CleanQuestionLine? {
        guard let item = pending.items.first, !pending.parts.isEmpty, pending.archiveNote?.isAll != true else {
            return nil
        }

        let kind = CleanQuestionLine.Kind(item, moveToTrash: moveToTrash)
        return CleanQuestionLine(
            kind: kind,
            names: CleanPrompt.capitalized(pending.partsSubject),
            size: SizeText.of(kilobytes: pending.kilobytes - (pending.archiveNote?.kilobytes ?? 0)),
        )
    }

    /// Ticked parts may belong to a project that is open in Xcode.
    private static func xcodeNote(for pending: PendingClean) -> String? {
        guard pending.xcodeOpen else {
            return nil
        }

        let (project, again) = pending.xcodeName.isEmpty
            ? ("one of these projects", "them")
            : (pending.xcodeName, "it")
        return "Xcode is open: if \(project) is open in it, close it there first."
            // Not what an archive holds.
            + (pending.archiveNote == nil ? " Xcode builds \(again) again either way." : "")
    }
}
