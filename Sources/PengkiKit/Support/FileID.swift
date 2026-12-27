import Darwin

/// Which file or folder something is, whatever its path: it keeps this when
/// it is renamed or moved on the same volume.
struct FileID: Hashable {
    private let device: dev_t
    private let inode: ino_t

    init(_ status: stat) {
        self.device = status.st_dev
        self.inode = status.st_ino
    }

    /// What is at `path` itself, a symlink too; nil when nothing is.
    init?(_ path: String) {
        var status = stat()
        guard unsafe lstat(path, &status) == 0 else {
            return nil
        }

        self.init(status)
    }

    /// What `name` is in an open directory, a symlink too; nil when nothing is.
    init?(_ name: String, in directory: Int32) {
        var status = stat()
        guard unsafe fstatat(directory, name, &status, AT_SYMLINK_NOFOLLOW) == 0 else {
            return nil
        }

        self.init(status)
    }
}
