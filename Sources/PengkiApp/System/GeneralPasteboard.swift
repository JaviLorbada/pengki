import AppKit

/// The general pasteboard, the one Copy and Paste use: what was there gives
/// way to the text.
@MainActor
struct GeneralPasteboard: TextCopying {
    func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
