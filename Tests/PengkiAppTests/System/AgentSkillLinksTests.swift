import Foundation
import Testing
@testable import PengkiApp

@MainActor
@Suite("The coding agents' links to the skill")
struct AgentSkillLinksTests {
    private let temp = TemporaryHome()

    @Test
    func `lists an agent only once its own folder is in the home folder, a linked one too`() throws {
        let links = AgentSkillLinks(home: self.temp.path)
        #expect(links.agents.isEmpty)

        FileManager.default.makeFolder("\(self.temp.path)/.codex")
        #expect(links.agents == [.codex])
        // A folder kept with the person's dotfiles, linked in.
        FileManager.default.makeFolder("\(self.temp.root)/dotfiles/claude")
        try FileManager.default.createSymbolicLink(
            atPath: "\(self.temp.path)/.claude",
            withDestinationPath: "\(self.temp.root)/dotfiles/claude",
        )
        #expect(links.agents == [.claudeCode, .codex])
    }
}
