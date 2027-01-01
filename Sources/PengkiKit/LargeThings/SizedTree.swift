import Darwin
import System

/// Adds up one folder's walk into a tree of its big folders and files, as the
/// walk goes: a folder comes again after its insides, and by then its size is known.
struct SizedTree {
    private struct OpenFolder {
        let path: String
        let name: String
        let level: Int
        var blocks: Int64 = 0
        var newest = Int.min
        var leavesOut = false
        /// Whether something in it, though named, couldn't be looked at.
        var hidesSome = false
        var children: [SizedNode] = []
    }

    /// The smallest worth keeping, in 512-byte blocks.
    private let minimumBlocks: Int64
    private let excluded: Set<String>
    private let places: LargeThingsPlaces
    /// Whether to keep out of what macOS guards, since looking there would make it ask.
    private let avoidsGuarded: Bool
    private var folders: [OpenFolder] = []
    /// The walk's, and those of the walks before it.
    private(set) var hardLinks: HardLinks
    private var device: dev_t?
    private(set) var missed: [MissedFolder] = []
    /// The whole folder, once its walk ends; nil when nothing in it is big.
    private(set) var root: SizedNode?
    /// Whether the walk went all through it; false when it never could begin.
    private(set) var hasEnded = false

    init(
        minimumKilobytes: Int64,
        excluded: Set<String>,
        places: LargeThingsPlaces,
        avoidsGuarded: Bool,
        hardLinks: HardLinks = HardLinks(),
    ) {
        self.minimumBlocks = minimumKilobytes * 2
        self.excluded = excluded
        self.places = places
        self.avoidsGuarded = avoidsGuarded
        self.hardLinks = hardLinks
    }

    mutating func visit(_ entry: FileTree.Entry) -> FileTree.Decision {
        switch entry.kind {
        case .directory:
            return self.open(entry)
        case .directoryPost:
            // One that was skipped comes again too, and was never opened.
            if self.folders.last?.level == entry.level {
                self.close(entry)
            }
        case .unreadable:
            self.miss(entry.path, .refused)
            if self.folders.last?.level == entry.level {
                self.close(entry)
            }
        case .error:
            // A file gone since its folder was read takes nothing. Any other
            // has a size nobody knows, and its folder is named for all of them.
            if entry.error != .noSuchFileOrDirectory, let folder = self.folders.last, !folder.hidesSome {
                self.folders[self.folders.count - 1].hidesSome = true
                self.miss(folder.path, .refused)
            }
        case .other:
            self.add(entry)
        }
        return .proceed
    }

    private mutating func open(_ entry: FileTree.Entry) -> FileTree.Decision {
        guard let status = entry.status else {
            return .skipChildren
        }

        if self.excluded.contains(entry.path) {
            self.leaveOut()
            return .skipChildren
        }
        if self.avoidsGuarded, self.places.isGuarded(entry.path, named: entry.name) {
            self.miss(entry.path, .wouldAsk)
            return .skipChildren
        }
        let device = self.device ?? status.st_dev
        self.device = device
        // Another disk's files take nothing here, and what iCloud keeps only
        // on its servers takes nothing either: reading it would download it.
        guard status.st_dev == device, status.st_flags & UInt32(SF_DATALESS) == 0 else {
            return .skipChildren
        }

        self.folders.append(OpenFolder(path: entry.path, name: entry.name, level: entry.level))
        return .proceed
    }

    private mutating func close(_ entry: FileTree.Entry) {
        let folder = self.folders.removeLast()
        let node = SizedNode(
            path: folder.path,
            name: folder.name,
            isFolder: true,
            blocks: folder.blocks + Int64(entry.status?.st_blocks ?? 0),
            newest: max(folder.newest, entry.status?.st_mtimespec.tv_sec ?? .min),
            leavesOut: folder.leavesOut,
            children: folder.children,
        )
        if self.folders.isEmpty {
            self.root = node.blocks >= self.minimumBlocks ? node : nil
            self.hasEnded = true
        } else {
            self.add(node)
        }
    }

    private mutating func add(_ entry: FileTree.Entry) {
        guard let status = entry.status, !self.folders.isEmpty else {
            return
        }

        let blocks = self.hardLinks.blocks(of: status)
        let newest = status.st_mtimespec.tv_sec
        guard blocks >= self.minimumBlocks else {
            self.folders[self.folders.count - 1].blocks += blocks
            self.folders[self.folders.count - 1].newest = max(self.folders[self.folders.count - 1].newest, newest)
            return
        }

        self.add(SizedNode(
            path: entry.path,
            name: entry.name,
            isFolder: false,
            blocks: blocks,
            newest: newest,
            leavesOut: false,
            children: [],
        ))
    }

    private mutating func add(_ node: SizedNode) {
        let last = self.folders.count - 1
        self.folders[last].blocks += node.blocks
        self.folders[last].newest = max(self.folders[last].newest, node.newest)
        self.folders[last].leavesOut = self.folders[last].leavesOut || node.leavesOut
        if node.blocks >= self.minimumBlocks {
            self.folders[last].children.append(node)
        }
    }

    private mutating func miss(_ path: String, _ reason: MissedFolder.Reason) {
        self.missed.append(MissedFolder(path: path, reason: reason))
        self.leaveOut()
    }

    private mutating func leaveOut() {
        if !self.folders.isEmpty {
            self.folders[self.folders.count - 1].leavesOut = true
        }
    }
}
