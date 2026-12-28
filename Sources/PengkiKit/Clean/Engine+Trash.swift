extension Engine {
    /// Moves `path` to the Trash, which goes by the path once more: another
    /// folder can take it after `approved` was noted and checked. Nobody
    /// checked that one, so it goes back and stays, or the warning says where
    /// in the Trash it is, while it is still there.
    func trash(_ path: String, approved: FileID, of item: Item) async throws -> CleanOutcome.Attempt {
        let trashed = try tools.trash.trash(path)
        let landed = FileID(trashed)
        let removed = CleanOutcome.Removed(original: path, trashed: trashed, trashedID: landed)
        guard let landed, approved.isAnother(than: landed, keepsIDs: FileSystem.keepsFileIDs(trashed)) else {
            return .removed(removed)
        }

        var swapped = CleanOutcome(item: item, mode: .trash)
        swapped.removed = [removed]
        let warning = "Skipped \(policy.tilde(path)): another folder took its place since Pengki checked it."
        guard await self.putBack(swapped).restored != [path] else {
            return .kept(warning: warning)
        }

        let place = FileID(trashed) == landed ? "is in the Trash" : "is no longer where the Trash had it"
        return .kept(warning: "\(warning) It couldn't be put back, and \(place): \(policy.tilde(trashed))")
    }
}
