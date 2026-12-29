import Foundation
@testable import PengkiKit

/// An Xcode archive in a folder, where a search of that folder can't get to.
struct HiddenArchive {
    /// What keeps the search out.
    enum Obstacle: CaseIterable {
        case noPermission
        /// A path too long from `/`, where the search starts, yet not from
        /// the folder's parent, where deleting for good does.
        case longPath
    }

    /// The first folder on the way to it.
    private let top: String
    private let archive: Int32

    init(in folder: String, behind obstacle: Obstacle) {
        // One name at a time from inside, since no call takes a path too long.
        var names = ["private"]
        if obstacle == .longPath {
            let name = String(repeating: "n", count: 49)
            names = Array(repeating: name, count: (1070 - folder.utf8.count) / 50)
        }
        var inner = unsafe open(folder, O_RDONLY | O_DIRECTORY)
        for name in names + ["App.xcarchive"] {
            let outer = inner
            unsafe mkdirat(outer, name, 0o755)
            inner = unsafe openat(outer, name, O_RDONLY | O_DIRECTORY)
            Foundation.close(outer)
        }
        Foundation.close(unsafe openat(inner, "file", O_CREAT | O_WRONLY, 0o644))
        self.archive = inner
        self.top = "\(folder)/\(names[0])"
        if obstacle == .noPermission {
            unsafe chmod(self.top, 0)
        }
    }

    /// Whether its file is still there, wherever its folder is now.
    var hasItsFile: Bool {
        unsafe faccessat(self.archive, "file", F_OK, 0) == 0
    }

    /// Removes it, which `FakeHome` can't do with a path too long.
    func close() {
        Foundation.close(self.archive)
        unsafe chmod(self.top, 0o755)
        try? TreeRemover().remove(self.top)
    }
}
