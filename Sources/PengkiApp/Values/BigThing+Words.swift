import PengkiKit

/// How the list and the inspector say one of the biggest things.
extension BigThing {
    /// What VoiceOver reads for its row.
    var accessibilityLabel: String {
        [self.name, self.detail, self.lastUse, SizeText.of(kilobytes: self.kilobytes), "on \(self.place.screen.title)"]
            .compactMap(\.self)
            .joined(separator: ", ")
    }

    /// What the inspector says about removing it.
    var whatHappens: String {
        let nothing = "Nothing is removed from this list."
        return self.freedKilobytes == 0
            ? "The \(self.place.screen.title) screen says what you would lose, and asks before it goes. \(nothing)"
            : "The \(self.place.screen.title) screen says what it is and what can go. \(nothing)"
    }
}
