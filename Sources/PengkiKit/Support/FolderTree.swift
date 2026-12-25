import Darwin
import System

/// A walk for a search by name: it hands over folders, and of everything
/// else only what is called `.git`. The names and kinds come from
/// `readdir`, so unlike `FileTree`, which stats every file, it stats only
/// what it hands over. Those come as `FileTree` gives them, in the same
/// order, except that a folder doesn't come again after its insides.
///
/// Paths stay the bytes the disk gave, so a name that isn't UTF-8 still
/// leads to its folder.
public struct FolderTree: FolderWalking {
    /// A path or a name as the disk gives it, ending in a NUL.
    private typealias Bytes = [CChar]

    /// Something to visit, with its status or why it has none.
    private struct Child {
        let name: Bytes
        let status: Result<stat, Errno>
    }

    /// A folder the walk is inside, and what is left to visit in it.
    private struct OpenFolder {
        let path: Bytes
        let status: stat
        /// Last first.
        var children: [Child]
    }

    public init() {}

    public func walk(_ root: String, _ visit: (FileTree.Entry) -> FileTree.Decision) {
        var status = stat()
        let failure = unsafe lstat(root, &status) == 0 ? nil : Errno(rawValue: errno)
        let name = Bytes(FileSystem.basename(root).utf8CString)
        var folders: [OpenFolder] = []
        var next: (path: Bytes, child: Child)? = (
            Bytes(root.utf8CString),
            Child(name: name, status: failure.map { .failure($0) } ?? .success(status)),
        )
        while let (path, child) = next {
            let entry = self.entry(for: child, at: path, inside: folders)
            var decision = visit(entry)
            if decision == .proceed, entry.kind == .directory, let status = entry.status {
                do throws(Errno) {
                    try folders.append(OpenFolder(
                        path: path,
                        status: status,
                        children: self.children(of: path).reversed(),
                    ))
                } catch {
                    decision = visit(FileTree.Entry(
                        path: entry.path,
                        name: entry.name,
                        level: entry.level,
                        kind: .unreadable,
                        status: status,
                        error: error,
                    ))
                }
            }
            if decision == .stop {
                return
            }
            next = self.next(in: &folders)
        }
    }

    /// What to visit next: in the innermost folder with something left.
    private func next(in folders: inout [OpenFolder]) -> (path: Bytes, child: Child)? {
        while let innermost = folders.indices.last {
            if let child = folders[innermost].children.popLast() {
                let slash = CChar(bitPattern: UInt8(ascii: "/"))
                var path = folders[innermost].path
                path.removeLast()
                // Only a root of / ends in one already.
                if path.last != slash {
                    path.append(slash)
                }
                return (path + child.name, child)
            }
            folders.removeLast()
        }
        return nil
    }

    /// The entry as fts gives it: an error when it can't be statted, or is a
    /// folder the walk is already inside.
    private func entry(for child: Child, at path: Bytes, inside folders: [OpenFolder]) -> FileTree.Entry {
        var kind = FileTree.Kind.error
        var error: Errno?
        switch child.status {
        case let .success(status) where (status.st_mode & S_IFMT) != S_IFDIR:
            kind = .other
        case let .success(status):
            let isInside = folders.contains {
                $0.status.st_ino == status.st_ino && $0.status.st_dev == status.st_dev
            }
            kind = isInside ? .error : .directory
        case let .failure(failure):
            error = failure
        }
        return FileTree.Entry(
            path: self.text(path),
            name: self.text(child.name),
            level: folders.count,
            kind: kind,
            status: kind == .error ? nil : try? child.status.get(),
            error: error,
        )
    }

    /// What may be a folder in `folder`, and `.git`, in the folder's own
    /// order. A disk that doesn't say what something is, which `DT_UNKNOWN`
    /// means, leaves it to its status.
    private func children(of folder: Bytes) throws(Errno) -> [Child] {
        guard let directory = unsafe opendir(folder) else {
            throw Errno(rawValue: errno)
        }

        defer { unsafe closedir(directory) }
        let git = Bytes(".git".utf8CString)
        let itselfAndParent = [Bytes(".".utf8CString), Bytes("..".utf8CString)]
        var children: [Child] = []
        while let entry = unsafe readdir(directory) {
            let type = unsafe Int32(entry.pointee.d_type)
            let length = unsafe Int(entry.pointee.d_namlen)
            let mayBeFolder = type == DT_DIR || type == DT_UNKNOWN
            // Most entries are files, and passed over before their name is read.
            guard mayBeFolder || length == git.count - 1 else {
                continue
            }

            let name = unsafe withUnsafeBytes(of: &entry.pointee.d_name) { bytes in
                unsafe Bytes(bytes.bindMemory(to: CChar.self).prefix(length + 1))
            }
            if name == git || (mayBeFolder && !itselfAndParent.contains(name)) {
                // From the open folder, as fts does: a path too long to
                // stat still has its last folder handed over.
                var status = stat()
                let isRead = unsafe fstatat(dirfd(directory), name, &status, AT_SYMLINK_NOFOLLOW) == 0
                children.append(Child(
                    name: name,
                    status: isRead ? .success(status) : .failure(Errno(rawValue: errno)),
                ))
            }
        }
        return children
    }

    private func text(_ bytes: Bytes) -> String {
        String(decoding: bytes.dropLast().lazy.map(UInt8.init(bitPattern:)), as: UTF8.self)
    }
}
