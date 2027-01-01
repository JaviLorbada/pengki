import PengkiKit

/// How the list and the inspector say one of the biggest things.
extension BigThing {
    /// What VoiceOver reads for its row.
    var accessibilityLabel: String {
        [
            self.name, self.detail, self.lastUse, SizeText.of(kilobytes: self.kilobytes),
            self.place.screen.map { "on \($0.title)" } ?? self.place.title,
        ]
        .compactMap(\.self)
        .joined(separator: ", ")
    }

    /// What the inspector says about removing one that a screen lists.
    var whatHappens: String {
        guard let screen = self.place.screen else {
            return ""
        }

        return self.freedKilobytes == 0
            ? "The \(screen.title) screen says what you would lose, and asks before it goes."
            : "The \(screen.title) screen says what it is and what can go."
    }

    /// What its badge, or its plain words, stand for.
    var lastUseStatus: StatusColor {
        self.isInTrash ? .done : StatusColor(lastUse: self.recency)
    }

    /// The title of the inspector's section for it.
    var lastUseTitle: String {
        self.isInTrash ? "Now" : self.place.screen == nil ? "Last change" : "Last use"
    }

    /// What Finder can show of it: nothing is there while it is in the Trash.
    var pathInFinder: String? {
        self.isInTrash ? nil : self.place.path
    }

    /// What the inspector's button does.
    var openTitle: String {
        self.place.screen.map { "Show in \($0.title)" } ?? "Reveal in Finder"
    }
}
