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
    /// The folders a put back couldn't move back; `strays` are those where
    /// something else stands now.
    case notPutBack([String], strays: [String] = [])

    /// What `putBack` couldn't move back, with each path as `tilde` shows it.
    init(_ putBack: PutBackOutcome, tilde: (String) -> String) {
        self = .notPutBack(
            putBack.failed.filter { !putBack.strays.contains($0) }.map(tilde),
            strays: putBack.strays.map(tilde),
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
        case let .notPutBack(folders, strays):
            folders.isEmpty && strays.isEmpty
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
            "The folders you ticked weren't cleaned"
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
        case let .notPutBack(folders, strays):
            let reasons = "Something now stands where they were, the folder that held them changed, or Pengki can't "
                + "tell if the ones in the Trash are the same. Look for them there:"
            let left = folders.isEmpty ? [] : [reasons, AlertLines(folders).text]
            return AlertLines((strays.isEmpty ? [] : [self.lines(strays: strays).text]) + left).whole
        }
    }

    /// Every line, when the message has only the first few or sums them up;
    /// empty when it says everything.
    var list: [String] {
        // Each is shortened by itself.
        let lines = switch self {
        case let .leftAlone(items, gone):
            [AlertLines(items.flatMap(\.lines) + gone)]
        case let .notPutBack(folders, strays):
            [self.lines(strays: strays), AlertLines(folders)]
        case .notQuit,
             .appsOpen,
             .rowsTaken,
             .cleanedMeanwhile:
            [AlertLines]()
        }
        return lines.contains(where: \.isShortened) ? lines.flatMap(\.lines) : []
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
