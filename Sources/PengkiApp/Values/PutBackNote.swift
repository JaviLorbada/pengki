import PengkiKit

/// What the biggest things' screen says of one that Put Back couldn't bring
/// back, in the words a clean has; nil when it came.
struct PutBackNote {
    let text: String?

    init(_ outcome: PutBackOutcome, name: String) {
        if outcome.failed.isEmpty {
            self.text = nil
        } else if !outcome.missing.isEmpty {
            self.text = "“\(name)” is no longer in the Trash, so Pengki can't put it back."
        } else if !outcome.replaced.isEmpty {
            self.text = "Something new is where “\(name)” was, and Pengki never replaces it. It is still in the Trash."
        } else if !outcome.strays.isEmpty {
            self.text = "Something else is now where “\(name)” was. Look for “\(name)” in the Trash."
        } else {
            self.text = "Couldn't put back “\(name)”. Look in the Trash, unless it was emptied."
        }
    }
}
