/// A group a scan lists once its items are in, which no item stands for.
enum ScanListing: Sendable, CaseIterable {
    /// Installed Xcodes, simulator runtimes and the rest.
    case extras
    /// Git worktrees, which wait for the walk through the project folders.
    case worktrees
    /// What Android Studio keeps.
    case android
    /// What coding agents and AI tools keep.
    case agents

    /// Whether a scan with this config lists it.
    func isIncluded(in config: ScanConfig) -> Bool {
        switch self {
        case .extras:
            config.includeExtras
        case .worktrees:
            config.includeExtras && config.includeWorktrees
        case .android:
            config.includeAndroid
        case .agents:
            config.includeAgents
        }
    }

    /// Lists it, as the event that carries the listing.
    func scan(in context: ScanContext) async -> ScanEvent {
        switch self {
        case .extras:
            await .extras(ExtrasScanner().scan(in: context))
        case .worktrees:
            await .worktrees(WorktreeScanner().scan(in: context))
        case .android:
            await .android(AndroidScanner().scan(in: context))
        case .agents:
            await .agents(AgentScanner().scan(in: context))
        }
    }
}
