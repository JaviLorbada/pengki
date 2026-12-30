/// An `.ini` file in `~/.android/avd`. Android Studio lists an emulator by
/// it, and the emulator starts by its name.
struct EmulatorStartFile {
    let path: String
    /// Nil for a link, or when the file or a folder it names can't be read: no
    /// telling what it starts.
    private let leads: [FileID]?
    /// Nil when nothing is there, or a folder by its name.
    let id: FileID?
    /// Those it names, whether they are there or not.
    private let folders: [String]

    /// `android` is `~/.android`, where a relative path starts, wherever its
    /// `avd` folder leads.
    init(_ path: String, android: String) {
        self.path = path
        self.id = FileSystem.isRegularFile(path) || FileSystem.isSymlink(path) ? FileID(path) : nil
        // Its kind first: reading a pipe would wait for ever.
        guard FileSystem.isRegularFile(path), !FileSystem.isSymlink(path) else {
            self.leads = nil
            self.folders = []
            return
        }

        let properties = Properties(path)
        guard properties.isRead else {
            self.leads = nil
            self.folders = []
            return
        }

        // Android Studio reads `path` first and the emulator `path.rel`, which
        // starts in `~/.android`. Each takes the other when its folder is gone.
        let folders = [properties["path"], properties["path.rel"].map { "\(android)/\($0)" }].compactMap(\.self)
        self.folders = folders
        self.leads = folders.contains { FileSystem.lookupFailure($0, followingLinks: true) != nil }
            ? nil
            : folders.filter(FileSystem.isDirectory).compactMap { FileID(FileSystem.resolved($0)) }
    }

    /// What the emulator starts by.
    var name: String {
        FileSystem.basename(self.path).removingSuffix(".ini")
    }

    /// Where it leads when that isn't `folder`: to one that is there, or else
    /// the first it names.
    func place(otherThan folder: FileID) -> String? {
        self.folders.first { FileSystem.isDirectory($0) && FileID(FileSystem.resolved($0)) != folder }
            ?? self.folders.first
    }

    /// Whether a folder it leads to is there.
    var leadsSomewhere: Bool {
        self.leads?.isEmpty == false
    }

    var isClear: Bool {
        self.leads != nil && self.id != nil
    }

    /// Whether it starts the emulator in `folder`, and no other.
    func starts(_ folder: FileID) -> Bool {
        self.leads.map { !$0.isEmpty && $0.allSatisfy { $0 == folder } } ?? false
    }
}
