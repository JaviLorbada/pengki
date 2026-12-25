@testable import PengkiApp

/// The coding agents a test puts on the Mac, none unless it says so, and a
/// `FakeAppLink` for each one's skill.
@MainActor
final class FakeSkillLinks: SkillLinking {
    var agents: [CodingAgent] = []
    let links = Dictionary(uniqueKeysWithValues: CodingAgent.allCases.map { ($0, FakeAppLink()) })

    func link(for agent: CodingAgent) -> any AppLinking {
        self.links[agent, default: FakeAppLink()]
    }
}
