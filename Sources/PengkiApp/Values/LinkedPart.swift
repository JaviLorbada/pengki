import PengkiKit

/// What Settings links from this copy of the app into the home folder, and
/// the words it uses for it.
enum LinkedPart: Hashable {
    case tool
    case skill(for: CodingAgent)

    /// Where the link goes, from the home folder.
    var pathInHome: String {
        switch self {
        case .tool:
            ".local/bin/\(ProductInfo.cliName)"
        case let .skill(agent):
            "\(agent.skillsFolder)/\(ProductInfo.cliName)"
        }
    }

    /// Where the part is inside an app. The tool's name differs from the
    /// app's executable only by case, so the two can't share `Contents/MacOS`.
    var pathInApp: String {
        switch self {
        case .tool:
            "Contents/Helpers/\(ProductInfo.cliName)"
        case .skill:
            "Contents/Resources/skills/\(ProductInfo.cliName)"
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
        case .skill:
            "the skill"
        }
    }

    /// What finds the part where the link puts it.
    var finder: String {
        switch self {
        case .tool:
            "Terminal"
        case let .skill(agent):
            agent.name
        }
    }

    /// What VoiceOver says for Install or Remove: "Install for Codex", as
    /// the coding agents' rows each have one.
    func spoken(_ action: String) -> String {
        switch self {
        case .tool:
            action
        case let .skill(agent):
            "\(action) for \(agent.name)"
        }
    }

    /// What the part is for, before Settings says what installing does. The
    /// coding agents' section says it once for all of them.
    var purpose: String {
        switch self {
        case .tool:
            "Runs \(ProductInfo.name)'s report and cleaning in Terminal and in scripts, as \(ProductInfo.cliName). "
        case .skill:
            ""
        }
    }
}
