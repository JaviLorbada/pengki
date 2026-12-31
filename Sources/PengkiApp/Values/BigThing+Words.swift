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

    /// What the inspector says about removing it.
    var whatHappens: String {
        let nothing = "Nothing is removed from this list."
        guard let screen = self.place.screen else {
            return "Pengki only shows this one. Look at it in Finder, and decide there. \(nothing)"
        }

        return self.freedKilobytes == 0
            ? "The \(screen.title) screen says what you would lose, and asks before it goes. \(nothing)"
            : "The \(screen.title) screen says what it is and what can go. \(nothing)"
    }

    /// What the inspector's button does.
    var openTitle: String {
        self.place.screen.map { "Show in \($0.title)" } ?? "Reveal in Finder"
    }
}
