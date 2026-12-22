/// Puts text on the pasteboard, as Copy does: a folder's path, for Copy
/// Path. Live, the general pasteboard; tests keep the text, so none
/// changes what the Mac has copied.
@MainActor
protocol TextCopying {
    func copy(_ text: String)
}
