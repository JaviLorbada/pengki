import PengkiKit

/// Where a clean goes: the window's by its toggle, the menu bar panel's always
/// to the Trash.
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
}
