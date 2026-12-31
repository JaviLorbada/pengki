import Darwin

/// `FileTree`'s walk, but of only what is on this disk: reading a folder that
/// iCloud or another provider keeps elsewhere would download it, so on the
/// walk's thread macOS doesn't.
struct LocalTree: FolderWalking {
    func walk(_ root: String, _ visit: (FileTree.Entry) -> FileTree.Decision) {
        let policy = getiopolicy_np(IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_THREAD)
        guard policy >= 0,
              setiopolicy_np(
                  IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES,
                  IOPOL_SCOPE_THREAD,
                  IOPOL_MATERIALIZE_DATALESS_FILES_OFF,
              ) == 0
        else {
            return
        }

        defer { _ = setiopolicy_np(IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_THREAD, policy) }
        FileTree().walk(root, visit)
    }
}
