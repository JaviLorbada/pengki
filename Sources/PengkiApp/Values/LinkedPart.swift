import PengkiKit

/// What Settings links from this copy of the app into the home folder, and
/// the words it uses for it.
enum LinkedPart: Hashable {
    case tool

    /// Where the link goes, from the home folder.
    var pathInHome: String {
        switch self {
        case .tool:
            ".local/bin/\(ProductInfo.cliName)"
        }
    }

    /// Where the part is inside an app. The tool's name differs from the
    /// app's executable only by case, so the two can't share `Contents/MacOS`.
    var pathInApp: String {
        switch self {
        case .tool:
            "Contents/Helpers/\(ProductInfo.cliName)"
        }
    }

    /// The link as Settings shows it: `~/.local/bin/pengki`.
    var link: String {
        "~/\(self.pathInHome)"
    }

    var title: String {
        switch self {
        case .tool:
            "the tool"
        }
    }

    /// What finds the part where the link puts it.
    var finder: String {
        switch self {
        case .tool:
            "Terminal"
        }
    }

    /// What the part is for, before Settings says what installing does.
    var purpose: String {
        switch self {
        case .tool:
            "Runs \(ProductInfo.name)'s report and cleaning in Terminal and in scripts, as \(ProductInfo.cliName). "
        }
    }
}
