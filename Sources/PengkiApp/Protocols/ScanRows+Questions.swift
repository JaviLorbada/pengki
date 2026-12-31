import PengkiKit

extension ScanRows {
    /// The question about cleaning `items` whole.
    func question(_ items: [Item], stage: PendingClean.Stage, mode: CleanMode?) -> PendingClean {
        PendingClean(items: items, stage: stage, rows: self.rows, mode: mode, tilde: self.tilde)
    }

    /// The question about cleaning `parts` of `item`, and `folders` with them,
    /// with the programs at work right now in those that had just changed.
    func partsQuestion(
        _ parts: Set<ItemPart>,
        _ folders: [CheckedFolder],
        of item: Item,
        apps: any RunningApps,
        stage: PendingClean.Stage,
    ) async -> PendingClean {
        let uncounted = self.rows[item]?.uncountedFolders(among: parts) ?? []
        let recent = uncounted.filter { $0.lastChange != nil }.map(\.path)
        let programs = recent.isEmpty ? [:] : await self.programs(in: recent)
        return CleanPrompt.partsQuestion(
            parts,
            folders: folders,
            of: item,
            in: self.rows[item]?.result,
            xcodeOpen: apps.running.contains(.xcode),
            now: self.now,
            programs: programs,
            stage: stage,
            tilde: self.tilde,
        )
    }
}
