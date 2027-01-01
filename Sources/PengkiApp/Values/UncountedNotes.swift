import PengkiKit

/// Why some of an item's folders aren't counted, under the inspector's list.
struct UncountedNotes {
    /// One for each reason there is.
    let texts: [String]

    init(_ result: ItemResult) {
        let folders = result.uncounted ?? []
        var texts: [String] = []
        if folders.contains(where: { $0.lastChange != nil }) {
            texts.append(
                "A folder that changed in the \(QuietTime().text) before the scan isn't counted, "
                    + "since something may be building in it. It goes only when you mark it.",
            )
        }
        if folders.contains(where: { !$0.archives.isEmpty }) {
            texts.append(
                "A folder with an Xcode archive isn't counted, since no build makes the archive again. "
                    + "It goes only when you mark it, and always to the Trash.",
            )
        }
        self.texts = texts
    }
}
