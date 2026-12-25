import Foundation

/// The coding agents in this home folder, and their links to the skill inside
/// this copy of the app: `~/.claude/skills/pengki` for Claude Code,
/// `~/.agents/skills/pengki` for Codex. Each is an `AppLink`, so it replaces
/// nothing that isn't its own.
@MainActor
struct AgentSkillLinks: SkillLinking {
    private let home: String
    private let bundle: URL

    init(home: String, bundle: URL = Bundle.main.bundleURL) {
        self.home = home
        self.bundle = bundle
    }

    var agents: [CodingAgent] {
        CodingAgent.allCases.filter { agent in
            let folder = URL(fileURLWithPath: "\(self.home)/\(agent.folder)").resolvingSymlinksInPath()
            return (try? folder.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
        }
    }

    func link(for agent: CodingAgent) -> any AppLinking {
        AppLink(.skill(for: agent), home: self.home, bundle: self.bundle)
    }
}
