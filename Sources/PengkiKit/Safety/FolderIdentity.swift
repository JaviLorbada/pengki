import Darwin

/// Which folder a path leads to, whatever the path is written like: its
/// volume and its number there.
struct FolderIdentity: Equatable {
    private let device: dev_t
    private let number: ino_t

    /// Nil when nothing at `path` can be looked at.
    init?(_ path: String) {
        var info = stat()
        guard unsafe stat(path, &info) == 0 else {
            return nil
        }

        self.device = info.st_dev
        self.number = info.st_ino
    }

    /// The folder at `path` and each one that holds it, up to `/`; nil when
    /// one of them can't be looked at.
    static func andParents(of path: String) -> [FolderIdentity]? {
        guard var folder = FileSystem.physicalDirectory(path), let first = FolderIdentity(folder) else {
            return nil
        }

        var identities = [first]
        while folder != "/" {
            folder = FileSystem.dirname(folder)
            guard let identity = FolderIdentity(folder) else {
                return nil
            }

            identities.append(identity)
        }
        return identities
    }
}
