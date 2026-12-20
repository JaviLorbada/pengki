import PengkiKit

/// The words a coding agent's screen uses for a part of what it keeps.
extension AgentPart.Kind {
    var title: String {
        switch self {
        case .history:
            "History"
        case .caches:
            "Caches"
        case .sandboxImages:
            "Sandbox images"
        }
    }

    /// Its SF Symbol.
    var symbol: String {
        switch self {
        case .history:
            "clock.arrow.circlepath"
        case .caches:
            "archivebox"
        case .sandboxImages:
            "shippingbox"
        }
    }
}

extension AgentTool {
    /// "12.3 GB of history and caches", its parts largest first.
    var summary: String {
        let parts = self.parts.map { $0.kind.title.lowercased() }
        let list = parts.count < 2
            ? parts.joined()
            : "\(parts.dropLast().joined(separator: ", ")) and \(parts[parts.count - 1])"
        return "\(SizeText.of(kilobytes: self.kilobytes)) of \(list)"
    }
}
