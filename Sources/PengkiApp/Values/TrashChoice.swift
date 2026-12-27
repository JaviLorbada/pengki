/// What Settings says under Cleaning, the choice between the Trash and
/// deleting for good.
struct TrashChoice {
    /// Whether the app starts with the Trash whatever was chosen, as a
    /// development build does in the account's own home.
    let startsWithTrash: Bool

    var note: String {
        let session = "The window's checkbox changes Cleaning for one session."
        return self.startsWithTrash
            ? "In your own home folder, a development build starts with the Trash each time. \(session)"
            : session
    }
}
