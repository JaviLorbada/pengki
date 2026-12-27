import PengkiKit

/// What the home folder has where a part of the app is linked, and what
/// Settings says about it.
enum LinkStatus: Equatable {
    /// This copy doesn't carry the part, as one run from its build folder.
    case notInApp
    /// The app was moved or renamed while it was open, so it isn't where it
    /// thinks it is.
    case appMoved
    /// macOS runs this copy from a temporary place, where a link would break.
    case appNotInPlace
    case notLinked
    /// macOS won't say what is there, as in a folder without permission.
    case unreadable
    /// A broken link to an app of this name: this app's, left behind when it
    /// moved. Installing replaces it.
    case leftBehind
    /// A broken link to `destination`, which may be another copy's.
    case broken(destination: String)
    /// The link is this copy's.
    case linked
    /// Something else has the name: a link to `destination`, or a file.
    case taken(destination: String?)

    var canInstall: Bool {
        self == .notLinked || self == .leftBehind
    }

    func note(for part: LinkedPart) -> String {
        let name = ProductInfo.name
        let link = part.link
        switch self {
        case .notInApp:
            return "This copy of \(name) doesn't have \(part.title) inside. The app from the releases page does."

        case .appMoved:
            return "\(name) was moved or renamed while it was open. Quit it and open it again, so the link leads to "
                + "where it is now."

        case .appNotInPlace:
            return "Move \(name) to Applications and open it from there first, so \(part.title) stays where "
                + "\(part.finder) finds it."

        case .notLinked:
            return "\(part.purpose)Installing adds a link to \(part.title) inside this app, \(link), and needs no "
                + "password."

        case .unreadable:
            return "\(name) can't see whether \(link) is there, because macOS doesn't let it into that folder. "
                + "Check the folder's permissions, then come back here."

        case .leftBehind:
            return "\(link) still points to where \(name) was before it moved. Install again to link it to "
                + "\(part.title) inside this app."

        case let .broken(destination):
            return "\(link) is already there, a broken link to \(destination). It could be another app's, so \(name) "
                + "leaves it alone. To use \(part.title) in this app, remove that link first."

        case .linked:
            return "\(link) is a link to \(part.title) inside this app, so the two update together."

        case let .taken(destination):
            let what = destination.map { ", a link to \($0)" } ?? ", and isn't a link to this app"
            return "\(link) is already there\(what), so \(name) leaves it alone. To use \(part.title) in this app, "
                + "move that one away first."
        }
    }
}
