/// A coding agent that can load Pengki's skill: Claude Code and Codex for now.
/// It counts as on this Mac when its own folder is in the home folder, where
/// it makes it the first time it runs.
enum CodingAgent: CaseIterable {
    case claudeCode
    case codex

    var name: String {
        switch self {
        case .claudeCode:
            "Claude Code"
        case .codex:
            "Codex"
        }
    }

    /// Its own folder, from the home folder. Only whether it's there is
    /// read, never what it holds.
    var folder: String {
        switch self {
        case .claudeCode:
            ".claude"
        case .codex:
            ".codex"
        }
    }

    /// Where it looks for the skills a person adds, from the home folder.
    var skillsFolder: String {
        switch self {
        case .claudeCode:
            ".claude/skills"
        case .codex:
            // Codex's folder for a person's own skills, which other agents read as well.
            ".agents/skills"
        }
    }
}
