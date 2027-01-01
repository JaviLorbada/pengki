import PengkiKit

/// The question before a folder in `~/.gradle`, or an emulator, goes to the
/// Trash: what comes after, and what needs care. Nothing in it says no: the
/// person decides.
struct TrashQuestion: Identifiable, Equatable {
    let entry: AndroidEntry
    /// What used it when it was asked.
    let use: AndroidUse
    /// Whether it is asked once more, as something started since.
    var isAgain = false

    var id: String {
        self.entry.id
    }

    var title: String {
        "Move \(self.entry.trashName) to the Trash?"
    }

    var destination: String {
        let remade = self.entry.isMadeAgain ? ", or a build makes it again" : ""
        let trash = "You can put it back until you quit \(ProductInfo.name)\(remade)."
        return self.isAgain ? "Something started since you were asked. \(trash)" : trash
    }

    var line: CleanQuestionLine {
        CleanQuestionLine(
            kind: self.entry.afterTrash,
            names: self.entry.title,
            size: SizeText.of(kilobytes: self.entry.kilobytes),
        )
    }

    /// A sentence or two each.
    var cautions: [String] {
        [self.entry.trashCaution].compactMap(\.self) + self.use.cautions
    }
}
