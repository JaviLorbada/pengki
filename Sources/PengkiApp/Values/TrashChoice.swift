/// The words of the choice between the Trash and deleting for good. A
/// development build has no choice in the account's own home: the Trash.
struct TrashChoice: Equatable {
    /// Whether the Trash is all there is.
    let isFixed: Bool

    /// The Overview's checkbox, longer where there's room.
    func title(wide: Bool) -> String {
        guard wide else {
            return "Move to Trash"
        }

        return self.isFixed
            ? "Move to Trash, always in a development build"
            : "Move to Trash, so anything can be put back"
    }

    var help: String {
        self.isFixed
            ? "A development build deletes nothing for good in your own home folder"
            : "Off deletes for good, after asking"
    }

    /// What Settings says under Cleaning.
    var note: String {
        self.isFixed ? "\(self.help)." : "The window's checkbox changes Cleaning for one session."
    }
}
