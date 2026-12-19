/// A coding agent or AI tool a scan found, and what it keeps, part by part.
/// Listed, never deleted.
public struct AgentTool: Sendable, Codable, Equatable, Identifiable {
    /// The tool's name, as its maker writes it.
    public let name: String
    /// What it keeps, the largest first: only the parts found on disk.
    public let parts: [AgentPart]

    public var id: String {
        self.name
    }

    /// Everything it keeps.
    public var kilobytes: Int64 {
        self.parts.reduce(0) { $0 + $1.kilobytes }
    }

    public init(name: String, parts: [AgentPart]) {
        self.name = name
        self.parts = parts
    }
}
