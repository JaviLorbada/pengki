import PengkiKit

/// What the window says after a clean, or a put back, that left something
/// alone. However much that is, the alert stays a few lines long, so it fits
/// the screen; the whole list waits behind Show All.
enum CleanNotice: Hashable, Identifiable {
    /// Xcode or Simulator didn't quit when asked, so nothing was cleaned.
    case notQuit([DeveloperApp])
    /// Xcode or Simulator opened after the question, so nothing was cleaned.
    case appsOpen(Set<DeveloperApp>)
    /// A scan, or another clean, took the rows between the question and the
    /// answer, so nothing was cleaned: said, not silently dropped.
    case rowsTaken
    /// The item was cleaned whole while its ticked folders, searched, waited
    /// for their question.
    case cleanedMeanwhile(Item)
    /// What a clean left alone. A few lines show as they are; more show a
    /// line an item, and the list has them all. `gone` has a line for each
    /// item whose folders were all gone before the clean.
    case leftAlone([LeftAlone], gone: [String] = [])
    /// The folders a put back couldn't move back, each in the list that says
    /// why: `strays` came out of the Trash as something else, `replaced` have
    /// something new in their place, and `missing` left the Trash. The first
    /// are the others.
    case notPutBack([String], strays: [String] = [], replaced: [String] = [], missing: [String] = [])

    /// What `putBack` couldn't move back, with each path as `tilde` shows it.
    init(_ putBack: PutBackOutcome, tilde: (String) -> String) {
        let explained = Set(putBack.strays + putBack.replaced + putBack.missing)
        self = .notPutBack(
            putBack.failed.filter { !explained.contains($0) }.map(tilde),
            strays: putBack.strays.map(tilde),
            replaced: putBack.replaced.map(tilde),
            missing: putBack.missing.map(tilde),
        )
    }

    var id: Self {
        self
    }

    /// Whether there's nothing to say: a clean or a put back left nothing alone.
    var isEmpty: Bool {
        switch self {
        case let .leftAlone(items, gone):
            items.allSatisfy(\.lines.isEmpty) && gone.isEmpty
        case let .notPutBack(folders, strays, replaced, missing):
            [folders, strays, replaced, missing].allSatisfy(\.isEmpty)
        case .notQuit,
             .appsOpen,
             .rowsTaken,
             .cleanedMeanwhile:
            false
        }
    }

    var title: String {
        switch self {
        case let .notQuit(apps):
            "\(apps.map(\.rawValue).joined(separator: " and ")) didn't quit"
        case .appsOpen,
             .rowsTaken:
            "Nothing was cleaned"
        case .cleanedMeanwhile:
            "The folders you marked weren't cleaned"
        case let .leftAlone(items, gone):
            if gone.isEmpty {
                "Some things were left alone"
            } else if items.allSatisfy(\.lines.isEmpty) {
                "Some things were already gone"
            } else {
                "Some things weren't cleaned"
            }
        case .notPutBack:
            "Some folders couldn't be put back"
        }
    }

    var message: String {
        switch self {
        case .notQuit:
            return "Nothing was cleaned. Quit them yourself, for example after saving your work, and clean again."
        case let .appsOpen(running):
            return StatusText.runningApps(running)
        case .rowsTaken:
            return "A scan started before you answered. Clean again once it's done."
        case let .cleanedMeanwhile(item):
            return "\(item.name) was cleaned before Pengki could ask. They are still there: scan again to clean them."
        case let .leftAlone(items, gone):
            let lines = AlertLines(items.flatMap(\.lines) + gone)
            guard lines.isShortened else {
                return lines.text
            }

            return AlertLines(items.filter { !$0.lines.isEmpty }.map(\.summary) + gone).text
        case .notPutBack:
            return AlertLines(self.reasons.flatMap { [$0.reason, $0.lines.text].compactMap(\.self) }).whole
        }
    }

    /// Every line, when the message has only the first few or sums them up;
    /// empty when it says everything.
    var list: [String] {
        switch self {
        case let .leftAlone(items, gone):
            let lines = AlertLines(items.flatMap(\.lines) + gone)
            return lines.isShortened ? lines.lines : []
        case .notPutBack:
            // Each reason's folders are shortened by themselves.
            let reasons = self.reasons
            return reasons.contains(where: \.lines.isShortened)
                ? reasons.flatMap { [$0.reason].compactMap(\.self) + $0.lines.lines }
                : []
        case .notQuit,
             .appsOpen,
             .rowsTaken,
             .cleanedMeanwhile:
            return []
        }
    }

    /// Each reason folders weren't put back, in the order the notice says
    /// them, with those folders; none for strays, whose lines each say it.
    private var reasons: [(reason: String?, lines: AlertLines)] {
        guard case let .notPutBack(folders, strays, replaced, missing) = self else {
            return []
        }

        let reasons = [
            (nil, self.lines(strays: strays)),
            (
                "Something new is in the same place, and Pengki never replaces it. Still in the Trash:",
                AlertLines(replaced),
            ),
            ("No longer in the Trash, so Pengki can't put back:", AlertLines(missing)),
            (
                "The folder that held them changed, or Pengki can't tell if the ones in the Trash are the same. "
                    + "Look for them there:",
                AlertLines(folders),
            ),
        ]
        return reasons.filter { !$0.1.lines.isEmpty }
    }

    private func lines(strays: [String]) -> AlertLines {
        AlertLines(strays.map {
            "Something else, probably from the Trash, is now at \($0). "
                + "Pengki can't tell where the folder you cleaned is now."
        })
    }

    /// Every line, a blank line apart, as Show All's sheet lists them; empty
    /// when the message says everything.
    var listText: String {
        AlertLines(self.list).whole
    }
}
