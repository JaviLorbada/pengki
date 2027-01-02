import Darwin

/// Why a big thing can't go to the Trash, whatever the person says. None is
/// about what they may lose, or about a program that has it open: the question
/// tells them that, and they choose.
public enum LargeThingProtection: Sendable, Equatable {
    /// It is macOS's, or every account's: outside the home and applications
    /// folders, or an app that macOS keeps for itself.
    case system
    /// Your home folder, or one that macOS or apps expect in it, such as
    /// Documents or anything directly in Library.
    case place
    /// It is in the Trash already, or is the Trash.
    case trash
    /// A git repository keeps its history in it.
    case history
    /// Another disk, or one is mounted in it and would go along.
    case otherDisk
    /// Nothing is there any more, or a link leads there.
    case moved
    /// Pengki can't tell what is there, such as in a folder it may not search.
    case unseen
    /// Another account owns it, as macOS does an app from the App Store:
    /// Finder can move it, with an administrator's password.
    case administrator

    /// Nil when someone may pick it. The rules go by where it really is.
    init?(_ thing: LargeThing, policy: PathPolicy, places rules: LargeThingsPlaces) {
        let path = thing.path
        let parent = FileSystem.dirname(path)
        guard !rules.isPlace(path), !policy.homeReal.bytesEqual(path) else {
            self = policy.isInsideOrHome(path) ? .place : .system
            return
        }
        guard let root = rules.root(of: path) else {
            self = .system
            return
        }

        // "Documents/" and "documents" are Documents too, which the rules know
        // only by the name it has on disk.
        var status = stat()
        guard unsafe lstat(path, &status) == 0, status.st_mode & S_IFMT != S_IFLNK,
              FileSystem.physicalDirectory(parent)?.bytesEqual(parent) == true,
              status.st_mode & S_IFMT != S_IFDIR || FileSystem.resolved(path).bytesEqual(path),
              let rootID = FileID(root)
        else {
            self = FileSystem.lookupFailure(path) == nil ? .moved : .unseen
            return
        }
        guard FileID(status).isOnSameDisk(as: rootID) else {
            self = .otherDisk
            return
        }
        guard status.st_flags & UInt32(SF_RESTRICTED | SF_NOUNLINK | SF_IMMUTABLE) == 0 else {
            self = .system
            return
        }

        // One that holds a place would take it along. An app's own store,
        // such as Mail's, can go: the question says whose it is.
        let library = "\(policy.homeReal)/Library"
        guard !parent.bytesEqual(library) || rules.libraries.contains(path),
              !"\(path)/".hasBytePrefix("\(rules.photos)/"),
              !rules.places.contains(where: { $0.hasBytePrefix("\(path)/") })
        else {
            self = .place
            return
        }
        guard !"\(path)/".hasBytePrefix("\(rules.trash)/") else {
            self = .trash
            return
        }
        guard !path.lowercased().split(separator: "/").contains(".git") else {
            self = .history
            return
        }

        // Moving a folder writes to it too: its `..` changes.
        let written = status.st_mode & S_IFMT == S_IFDIR ? [parent, path] : [parent]
        guard written.allSatisfy({ unsafe access($0, W_OK) == 0 }) else {
            self = .administrator
            return
        }

        return nil
    }
}
