import PengkiKit

/// Where a clean goes: the window's by its toggle, the menu bar panel's always
/// to the Trash. And whether it asks first.
extension CleaningModel {
    func requestClean(_ items: [Item]) async {
        await self.request(items, mode: nil)
    }

    func requestTrash(_ items: [Item]) async {
        self.takenForPanel = []
        await self.request(items.filter { !$0.cleanedByItsTool }, mode: .trash)
    }

    func movesToTrash(_ pending: PendingClean) -> Bool {
        self.resolved(pending.mode) == .trash
    }

    /// `mode`, or what the window's toggle says without one.
    func resolved(_ mode: CleanMode?) -> CleanMode {
        mode ?? (self.moveToTrash ? .trash : .delete)
    }

    /// Whether these items need a yes first: everything does when deleting
    /// for good, and Simulators and Homebrew always, since their tools delete
    /// them. Parts of what Xcode builds into do while Xcode is open, which
    /// may have the project open, and a clean that takes a folder kept for a git
    /// repository or a worktree's commits, or one that doesn't count, always
    /// does.
    func needsConfirmation(_ items: [Item], parts: Set<ItemPart> = [], mode: CleanMode? = nil) -> Bool {
        self.resolved(mode) == .delete || items.contains(where: \.cleanedByItsTool)
            || (!parts.isEmpty && self.apps.running.contains(.xcode) && items.contains(where: \.xcodeBuildsInto))
            || items.contains { self.scan.rows[$0]?.cleanTakesKeptFolder(parts) ?? false }
            || items.contains { self.scan.rows[$0]?.uncountedFolders(among: parts).isEmpty == false }
    }
}
