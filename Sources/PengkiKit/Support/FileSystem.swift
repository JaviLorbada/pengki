import Darwin
import Foundation
import System

/// Thin wrappers over the POSIX calls the bash script relied on through `test`,
/// `cd -P`, `basename`, `dirname` and globbing, so each check means exactly what
/// it meant there.
enum FileSystem {
    /// `[[ -d path ]]`: a directory, following symlinks.
    static func isDirectory(_ path: String) -> Bool {
        var info = stat()
        return unsafe stat(path, &info) == 0 && (info.st_mode & S_IFMT) == S_IFDIR
    }

    /// Whether `path` is a directory, following symlinks, or can't be looked at,
    /// so that it may be one.
    static func mayBeDirectory(_ path: String) -> Bool {
        self.isDirectory(path) || !self.exists(path)
    }

    /// `[[ -f path ]]`: a regular file, following symlinks.
    static func isRegularFile(_ path: String) -> Bool {
        var info = stat()
        return unsafe stat(path, &info) == 0 && (info.st_mode & S_IFMT) == S_IFREG
    }

    /// `[[ -L path ]]`: the path itself is a symlink.
    static func isSymlink(_ path: String) -> Bool {
        var info = stat()
        return unsafe lstat(path, &info) == 0 && (info.st_mode & S_IFMT) == S_IFLNK
    }

    /// `[[ -e path ]]`: something exists there, following symlinks.
    static func exists(_ path: String) -> Bool {
        var info = stat()
        return unsafe stat(path, &info) == 0
    }

    /// `[[ -e path || -L path ]]`: something exists there, counting broken symlinks.
    static func existsOrIsSymlink(_ path: String) -> Bool {
        var info = stat()
        return unsafe lstat(path, &info) == 0
    }

    /// Why nothing at `path` can be looked at, when that isn't because
    /// nothing is there: such as a parent folder that can't be searched.
    static func lookupFailure(_ path: String, followingLinks: Bool = false) -> Errno? {
        var info = stat()
        guard unsafe (followingLinks ? stat(path, &info) : lstat(path, &info)) != 0 else {
            return nil
        }

        let reason = Errno(rawValue: errno)
        return [.noSuchFileOrDirectory, .notDirectory].contains(reason) ? nil : reason
    }

    /// Whether something keeps `path` from being read; no when nothing is there.
    static func isUnreadable(_ path: String) -> Bool {
        unsafe access(path, R_OK) != 0
            && ![.noSuchFileOrDirectory, .notDirectory].contains(Errno(rawValue: errno))
    }

    /// Whether the folder at `path`, or one around it, is closed, so that its
    /// entries can't be read: no when nothing is there. Nor for one macOS
    /// guards, its errno `EPERM`, where a walk says so.
    static func isClosedFolder(_ path: String) -> Bool {
        guard unsafe access("\(path)/.", R_OK | X_OK) != 0 else {
            return false
        }

        return ![.noSuchFileOrDirectory, .notDirectory, .notPermitted].contains(Errno(rawValue: errno))
    }

    /// Whether what is moved within the volume `path` is on keeps its
    /// `FileID`; false when the volume doesn't say.
    static func keepsFileIDs(_ path: String) -> Bool {
        let values = try? URL(fileURLWithPath: path).resourceValues(forKeys: [.volumeSupportsPersistentIDsKey])
        return values?.volumeSupportsPersistentIDs ?? false
    }

    /// Modification time in seconds, of the path itself (`stat -f %m`).
    static func modificationTime(_ path: String) -> Int {
        var info = stat()
        guard unsafe lstat(path, &info) == 0 else {
            return 0
        }

        return Int(info.st_mtimespec.tv_sec)
    }

    /// Birth time in seconds, of the path itself (`stat -f %B`).
    static func birthTime(_ path: String) -> Int {
        var info = stat()
        guard unsafe lstat(path, &info) == 0 else {
            return 0
        }

        return Int(info.st_birthtimespec.tv_sec)
    }

    /// `cd -P -- path && pwd -P`: the directory with every symlink and `..`
    /// resolved, or nil when it isn't a directory you can enter.
    static func physicalDirectory(_ path: String) -> String? {
        guard !path.isEmpty, let resolved = unsafe realpath(path, nil) else {
            return nil
        }

        defer { unsafe free(resolved) }
        let real = unsafe String(cString: resolved)
        guard self.isDirectory(real), unsafe access(real, X_OK) == 0 else {
            return nil
        }

        return real
    }

    /// `path` with its links resolved as far as it can be looked at: what is
    /// gone, or in a closed folder, keeps its name.
    static func resolved(_ path: String) -> String {
        if let real = unsafe realpath(path, nil) {
            defer { unsafe free(real) }
            return unsafe String(cString: real)
        }
        guard path.utf8.contains(UInt8(ascii: "/")), path != "/" else {
            return path
        }

        let parent = self.resolved(self.dirname(path))
        return "\(parent == "/" ? "" : parent)/\(self.basename(path))"
    }

    /// Names inside a directory, without `.` and `..`, in no particular order.
    /// Follows the directory itself when it is a symlink, like a glob does.
    static func childNames(_ directory: String) -> [String] {
        self.listing(directory).names
    }

    /// The same, and whether they are all of them. A folder may not open though
    /// its permissions allow it, as when the app has too many files open.
    static func listing(_ directory: String) -> FolderListing {
        let isGone = { [ENOENT, ENOTDIR].contains($0) }
        guard let dir = unsafe opendir(directory) else {
            return FolderListing(names: [], isWhole: isGone(errno))
        }

        defer { unsafe closedir(dir) }
        var names: [String] = []
        while true {
            // At the end it stays 0.
            errno = 0
            guard let entry = unsafe readdir(dir) else {
                return FolderListing(names: names, isWhole: errno == 0 || isGone(errno))
            }

            let name = unsafe withUnsafePointer(to: &entry.pointee.d_name) {
                unsafe $0.withMemoryRebound(to: CChar.self, capacity: Int(entry.pointee.d_namlen) + 1) {
                    unsafe String(cString: $0)
                }
            }
            if name != ".", name != ".." {
                names.append(name)
            }
        }
    }

    /// What a file of git's own holds, without the line endings after it, as
    /// git reads one: a folder's name may hold a line ending too.
    static func gitText(of path: String) -> String? {
        guard self.isRegularFile(path), !self.isSymlink(path),
              let data = FileManager.default.contents(atPath: path),
              let text = String(data: data, encoding: .utf8)
        else {
            return nil
        }

        let end = text.unicodeScalars.lastIndex { $0 != "\n" && $0 != "\r" }
        return end.map { String(text.unicodeScalars[...$0]) } ?? ""
    }

    /// The `basename` utility.
    static func basename(_ path: String) -> String {
        let bytes = path.utf8.withoutTrailingSlashes
        guard bytes.count > 1, let slash = bytes.lastIndex(of: UInt8(ascii: "/")) else {
            return String(decoding: bytes, as: UTF8.self)
        }

        return String(decoding: bytes[slash...].dropFirst(), as: UTF8.self)
    }

    /// The `dirname` utility.
    static func dirname(_ path: String) -> String {
        let bytes = path.utf8.withoutTrailingSlashes
        guard let slash = bytes.lastIndex(of: UInt8(ascii: "/")) else {
            return "."
        }

        let parent = bytes[..<slash].withoutTrailingSlashes
        return parent.isEmpty ? "/" : String(decoding: parent, as: UTF8.self)
    }

    /// `fnmatch(3)` without flags, as `find -name` uses it.
    static func matches(_ name: String, pattern: String) -> Bool {
        unsafe fnmatch(pattern, name, 0) == 0
    }
}

extension BidirectionalCollection<UInt8> {
    /// A path's bytes without the slashes at its end, but for one that is all
    /// of it. In bytes, since a slash and an accent after it are one `Character`.
    fileprivate var withoutTrailingSlashes: SubSequence {
        var trimmed = self[...]
        while trimmed.count > 1, trimmed.last == UInt8(ascii: "/") {
            trimmed = trimmed.dropLast()
        }
        return trimmed
    }
}

extension String {
    /// Byte equality, the way bash compares paths. Swift's `==` treats
    /// canonically equivalent strings as equal, which is not what a path check wants.
    func bytesEqual(_ other: String) -> Bool {
        utf8.elementsEqual(other.utf8)
    }

    func hasBytePrefix(_ prefix: String) -> Bool {
        utf8.starts(with: prefix.utf8)
    }

    /// Strips one trailing occurrence of `suffix`, like `${value%suffix}`.
    func removingSuffix(_ suffix: String) -> String {
        guard utf8.count >= suffix.utf8.count, utf8.reversed().starts(with: suffix.utf8.reversed()) else {
            return self
        }

        let bytes = Array(utf8.dropLast(suffix.utf8.count))
        return String(decoding: bytes, as: UTF8.self)
    }

    /// Strips one leading occurrence of `prefix`, like `${value#prefix}`.
    func removingPrefix(_ prefix: String) -> String {
        guard self.hasBytePrefix(prefix) else {
            return self
        }

        return String(decoding: Array(utf8.dropFirst(prefix.utf8.count)), as: UTF8.self)
    }

    /// The first `count` bytes, backing off so a character is never split.
    func prefixBytes(_ count: Int) -> String {
        var result = ""
        var used = 0
        for character in self {
            let size = character.utf8.count
            if used + size > count {
                break
            }
            result.append(character)
            used += size
        }
        return result
    }
}

extension Sequence<String> {
    /// Sorted by bytes, as `sort` does under `LC_ALL=C`.
    func sortedBytewise() -> [String] {
        sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
    }

    /// Sorted by bytes with duplicates removed, as `sort -u` does under `LC_ALL=C`.
    func sortedUniqueBytewise() -> [String] {
        var result: [String] = []
        for path in self.sortedBytewise() where result.last.map({ !$0.bytesEqual(path) }) ?? true {
            result.append(path)
        }
        return result
    }
}
