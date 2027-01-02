import PengkiKit

/// A library people open in Photos, Mail or Messages, for the question about
/// it to say what they would lose.
enum AppLibrary: Equatable {
    /// One of someone's photo libraries, wherever it is.
    case photos
    /// What Mail keeps in Library.
    case mail
    /// What Messages keeps there.
    case messages

    /// Nil for anything else.
    init?(_ thing: LargeThing) {
        guard thing.kind == .library else {
            return nil
        }

        if thing.path.lowercased().hasSuffix(".photoslibrary") {
            self = .photos
        } else if thing.path.hasSuffix("/Library/Mail") {
            self = .mail
        } else if thing.path.hasSuffix("/Library/Messages") {
            self = .messages
        } else {
            return nil
        }
    }

    /// The question's title for what an app keeps in Library, which has no
    /// name people know; nil for a photo library.
    var storeTitle: String? {
        switch self {
        case .photos:
            nil
        case .mail:
            "Move what Mail keeps on this Mac to the Trash?"
        case .messages:
            "Move what Messages keeps on this Mac to the Trash?"
        }
    }

    /// What goes, and that Pengki doesn't know where else it is: no app can ask
    /// macOS whether iCloud has it.
    /// - Parameter cloud: the cloud its folder goes from too.
    func loss(cloud: String?) -> String {
        let (loss, elsewhere) = switch self {
        case .photos:
            ("The pictures, videos and albums in it go from this Mac.", "iCloud still has them")
        case .mail:
            (
                "The mail on this Mac goes, also the mailboxes under On My Mac.",
                "your mail accounts still have the rest",
            )
        case .messages:
            ("The conversations on this Mac go, with their photos and files.", "iCloud still has them")
        }
        return cloud == nil ? "\(loss) Pengki can't tell whether \(elsewhere)." : loss
    }
}
