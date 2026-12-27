import Foundation
import Observation

/// Settings' Command Line tab: whether the tool inside the app is linked
/// into the person's `~/.local/bin`, and the skill into each coding agent's
/// skills folder; linking them, and taking the links away. The person can
/// change the links in Terminal as well, so Settings reads them again
/// whenever it shows.
@MainActor
@Observable
final class CommandLineToolViewModel {
    private(set) var status = LinkStatus.notInApp
    /// The coding agents on this Mac, each with its link to the skill.
    private(set) var skills: [(agent: CodingAgent, status: LinkStatus)] = []
    /// Why macOS refused the last change to the tool, until the next change.
    private(set) var error: String?
    /// Why macOS refused the last change to a skill, until the next change.
    private(set) var skillError: String?
    @ObservationIgnored private let toolLink: any AppLinking
    @ObservationIgnored private let skillLinks: any SkillLinking

    init(toolLink: any AppLinking, skillLinks: any SkillLinking) {
        self.toolLink = toolLink
        self.skillLinks = skillLinks
    }

    /// The skill runs `pengki`, which this app hasn't linked, whatever is in
    /// the way.
    var skillsNeedTool: Bool {
        self.status != .linked
    }

    func refresh() {
        self.status = self.toolLink.status
        self.skills = self.skillLinks.agents.map { ($0, self.skillLinks.link(for: $0).status) }
    }

    func install() {
        self.change(.tool) { try self.toolLink.link() }
    }

    func remove() {
        self.change(.tool) { try self.toolLink.unlink() }
    }

    func install(for agent: CodingAgent) {
        self.change(.skill(for: agent)) { try self.skillLinks.link(for: agent).link() }
    }

    func remove(for agent: CodingAgent) {
        self.change(.skill(for: agent)) { try self.skillLinks.link(for: agent).unlink() }
    }

    private func change(_ part: LinkedPart, _ change: () throws -> Void) {
        self.error = nil
        self.skillError = nil
        do {
            try change()
        } catch {
            switch part {
            case .tool:
                self.error = "The command line tool didn't change: \(error.localizedDescription)"
            case let .skill(agent):
                self.skillError = "The skill for \(agent.name) didn't change: \(error.localizedDescription)"
            }
        }
        self.refresh()
    }
}
