/// `git status --porcelain -z --ignored=matching`, read for what removing a
/// worktree would lose: its changes, and the files git ignores, which `git
/// worktree remove` deletes with it.
struct GitStatus {
    /// The files changed or not tracked, as it lists them.
    let changedFiles: [String]
    /// The paths git ignores, as it lists them, a folder with a trailing
    /// slash, leaving out build output and dependencies: the build folders
    /// the project search knows, such as `.build` or `node_modules`, a
    /// bundler's `dist` and the types Astro generates in `.astro`, and what
    /// is inside them. A Swift package's `.swiftpm` folder, which Xcode
    /// makes again when the package is opened, and Finder's `.DS_Store`
    /// files, which only remember how a folder looked, are left out too.
    let ignoredFiles: [String]
    /// All the paths git ignores, build output and dependencies too.
    let ignored: [String]

    /// Each entry is a status, a space and a path, ended by a NUL; a renamed
    /// or copied file's is followed by the path it came from. Read as bytes:
    /// a path starting with an accent makes one character with the space.
    init(_ porcelain: String) {
        var changed: [String] = []
        var ignored: [String] = []
        var cameFrom = false
        var hasConflicts = false
        for entry in porcelain.split(separator: "\0").map(String.init) {
            if cameFrom {
                cameFrom = false
            } else if entry.hasBytePrefix("!! ") {
                ignored.append(entry.removingPrefix("!! "))
            } else {
                hasConflicts = hasConflicts || ["DD", "AA"].contains(entry.prefix(2))
                    || entry.utf8.prefix(2).contains(UInt8(ascii: "U"))
                changed.append(String(decoding: entry.utf8.dropFirst(3), as: UTF8.self))
                cameFrom = entry.utf8.prefix(2).contains { $0 == UInt8(ascii: "R") || $0 == UInt8(ascii: "C") }
            }
        }
        self.changedFiles = changed
        self.hasConflicts = hasConflicts
        self.ignored = ignored
        // Builds write these too. Among the project search's build folders,
        // which it never looks inside, they would change what a scan finds.
        let buildFolders = ProjectSearch.buildFolderNames.union(["dist", ".astro"])
        // Not build output: the workspace Xcode makes for a Swift package and
        // each person's settings for it, which come back when it's opened.
        let packageWorkspace = ".swiftpm"
        // A build folder, a package's workspace or what's inside one: one of
        // its folders, never the file it names, is called like one. Or a
        // Finder file.
        self.ignoredFiles = ignored.filter { path in
            let parts = path.split(separator: "/", omittingEmptySubsequences: false)
            return parts.last != ".DS_Store"
                && !parts.dropLast().contains { buildFolders.contains(String($0)) || $0 == packageWorkspace }
        }
    }

    /// Whether a conflict is left in the index, as `git merge --squash` leaves.
    let hasConflicts: Bool

    /// Whether it lists a new folder as one, whatever is in it.
    var hasNewFolder: Bool {
        self.changedFiles.contains { $0.hasSuffix("/") }
    }

    var changes: Int {
        self.changedFiles.count
    }
}
