import PengkiKit

extension ScanRows {
    /// The question about cleaning `parts` of `item`, and `folders` with them.
    func partsQuestion(
        _ parts: Set<ItemPart>,
        _ folders: [CheckedFolder],
        of item: Item,
        apps: any RunningApps,
        stage: PendingClean.Stage,
    ) -> PendingClean {
        CleanPrompt.partsQuestion(
            parts,
            folders: folders,
            of: item,
            in: self.rows[item]?.result,
            xcodeOpen: apps.running.contains(.xcode),
            now: self.now,
            stage: stage,
        )
    }
}
