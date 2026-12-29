@testable import PengkiKit

/// A Trash that is a folder, and runs `onTrash` right before it moves
/// something and `onMoved` right after, and `onPutBack` right before it puts
/// something back and `onMovedBack` right after, for a test to change the disk
/// then.
struct HookedTrash: TrashService {
    let trash: FolderTrash
    var onTrash: @Sendable (String) throws -> Void = { _ in }
    var onMoved: @Sendable (String) throws -> Void = { _ in }
    var onPutBack: @Sendable (String) throws -> Void = { _ in }
    var onMovedBack: @Sendable (String) throws -> Void = { _ in }

    func trash(_ path: String) throws -> String {
        try self.onTrash(path)
        let trashed = try self.trash.trash(path)
        try self.onMoved(path)
        return trashed
    }

    func putBack(_ trashed: String, to original: String) throws {
        try self.onPutBack(trashed)
        try self.trash.putBack(trashed, to: original)
        try self.onMovedBack(original)
    }
}
