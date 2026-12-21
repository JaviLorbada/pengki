import PengkiKit

/// What `~/.local/bin` has under the command line tool's name, and what
/// Settings says about it.
enum ToolLinkStatus: Equatable {
    /// This copy carries no tool, as one run from its build folder.
    case noTool
    /// macOS runs this copy from a temporary place, where a link would break.
    case appNotInPlace
    case notLinked
    /// The link is this copy's.
    case linked
    /// Something else has the name: a link to `destination`, or a file.
    case taken(destination: String?)

    var canInstall: Bool {
        self == .notLinked
    }

    var note: String {
        let name = ProductInfo.name
        let link = "~/.local/bin/\(ProductInfo.cliName)"
        switch self {
        case .noTool:
            return "This copy of \(name) doesn't have the tool inside. The app from the releases page does."

        case .appNotInPlace:
            return "Move \(name) to Applications and open it from there first, so the tool stays where Terminal "
                + "finds it."

        case .notLinked:
            return "Runs \(name)'s report and cleaning in Terminal and in scripts, as \(ProductInfo.cliName). "
                + "Installing adds a link to the tool inside this app, \(link), and needs no password."

        case .linked:
            return "\(link) is a link to the tool inside this app, so the two update together."

        case let .taken(destination):
            let what = destination.map { ", a link to \($0)" } ?? ", and isn't a link to this app"
            return "\(link) is already there\(what), so \(name) leaves it alone. To use the tool in this app, "
                + "move that one away first."
        }
    }
}
