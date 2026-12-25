extension ItemResult {
    /// The result once `folder`, which Xcode didn't make, is gone. Only the
    /// list changes: it never was in the size or the paths.
    public func removing(_ folder: UnrecognizedFolder) -> ItemResult {
        var result = self
        result.unrecognized = self.unrecognized?.filter { !$0.path.bytesEqual(folder.path) }
        return result
    }

    /// The result with `folder` back in the list, never among the paths a
    /// clean of the item takes.
    public func restoring(_ folder: UnrecognizedFolder) -> ItemResult {
        var result = self.removing(folder)
        let folders = (result.unrecognized ?? []) + [folder]
        result.unrecognized = folders.sorted { $0.path.utf8.lexicographicallyPrecedes($1.path.utf8) }
        return result
    }
}
