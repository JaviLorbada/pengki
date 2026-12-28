import Foundation
import Testing
@testable import PengkiApp

@MainActor
@Suite("Settings' command line tool")
struct CommandLineToolViewModelTests {
    @Test
    func `Install links the tool, and Remove takes the link away`() {
        let link = FakeAppLink()
        let tool = CommandLineToolViewModel(toolLink: link, skillLinks: FakeSkillLinks())
        tool.refresh()
        #expect(tool.status == .notLinked)

        tool.install()
        #expect(tool.status == .linked)
        tool.remove()
        #expect(tool.status == .notLinked)
        #expect(link.asked == [true, false])
    }

    @Test
    func `a link changed outside the app shows once Settings reads it again`() {
        let link = FakeAppLink()
        let tool = CommandLineToolViewModel(toolLink: link, skillLinks: FakeSkillLinks())
        tool.refresh()

        link.status = .taken(destination: "/opt/homebrew/Cellar/pengki")
        tool.refresh()
        #expect(tool.status == .taken(destination: "/opt/homebrew/Cellar/pengki"))
    }

    @Test
    func `macOS refusing the change says why until the next one`() {
        let link = FakeAppLink()
        link.refusal = NSError(domain: "", code: 1, userInfo: [NSLocalizedDescriptionKey: "Permission denied"])
        let tool = CommandLineToolViewModel(toolLink: link, skillLinks: FakeSkillLinks())
        tool.refresh()
        tool.install()
        #expect(tool.status == .notLinked)
        #expect(tool.error == "The command line tool didn't change: Permission denied")

        link.refusal = nil
        tool.install()
        #expect(tool.status == .linked)
        #expect(tool.error == nil)
    }

    @Test
    func `lists only the coding agents on the Mac, and installs and removes the skill for each`() {
        let skills = FakeSkillLinks()
        skills.agents = [.codex]
        let tool = CommandLineToolViewModel(toolLink: FakeAppLink(), skillLinks: skills)
        tool.refresh()
        #expect(tool.skills.map(\.agent) == [.codex])

        tool.install(for: .codex)
        #expect(tool.skills.map(\.status) == [.linked])
        tool.remove(for: .codex)
        #expect(tool.skills.map(\.status) == [.notLinked])
        #expect(skills.links[.codex]?.asked == [true, false])
        #expect(skills.links[.claudeCode]?.asked == [])
    }

    @Test
    func `says the skill needs the tool until the tool is installed`() {
        let tool = CommandLineToolViewModel(toolLink: FakeAppLink(), skillLinks: FakeSkillLinks())
        tool.refresh()
        #expect(tool.skillsNeedTool)
        tool.install()
        #expect(!tool.skillsNeedTool)
    }

    @Test(arguments: [LinkStatus.taken(destination: "/opt/pengki"), .taken(destination: nil), .appNotInPlace])
    func `says the skill needs the tool also when the tool can't be installed`(status: LinkStatus) {
        let link = FakeAppLink()
        link.status = status
        let tool = CommandLineToolViewModel(toolLink: link, skillLinks: FakeSkillLinks())
        tool.refresh()
        #expect(tool.skillsNeedTool)
    }

    @Test
    func `macOS refusing a skill's change says why under the agents, not under the tool`() {
        let skills = FakeSkillLinks()
        skills.agents = [.claudeCode]
        skills.links[.claudeCode]?.refusal = NSError(
            domain: "",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: "Permission denied"],
        )
        let tool = CommandLineToolViewModel(toolLink: FakeAppLink(), skillLinks: skills)
        tool.install(for: .claudeCode)
        #expect(tool.skillError == "The skill for Claude Code didn't change: Permission denied")
        #expect(tool.error == nil)
    }

    @Test
    func `what couldn't go back is named as it is, without saying nothing changed`() {
        let refusal = SetAsideError(path: "/home/pengki.aside")
        let link = FakeAppLink()
        link.refusal = refusal
        let skills = FakeSkillLinks()
        skills.agents = [.codex]
        skills.links[.codex]?.refusal = refusal
        let tool = CommandLineToolViewModel(toolLink: link, skillLinks: skills)

        let words = "Something else took the link's place while Pengki was changing it, and couldn't be put back. "
            + "Pengki didn't delete it: it's now at /home/pengki.aside. Move it back if you need it."
        tool.remove()
        #expect(tool.error == words)
        tool.remove(for: .codex)
        #expect(tool.skillError == words)
    }
}
