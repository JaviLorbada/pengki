/// The coding agents on this Mac, and each one's link to the skill inside the
/// app. Both are on disk, where the person can change them too, so they are
/// read, never kept. Tests keep what was asked, so none links anything in the
/// real home.
@MainActor
protocol SkillLinking {
    /// The agents whose folder is in the home folder, in `CodingAgent`'s order.
    var agents: [CodingAgent] { get }
    func link(for agent: CodingAgent) -> any AppLinking
}
