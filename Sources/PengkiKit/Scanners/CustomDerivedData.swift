/// A DerivedData location chosen in Xcode's settings. It can be any folder,
/// one with projects in it too, so only what Xcode clearly made there is
/// cleaned: each project's build folder and the shared caches.
struct CustomDerivedData {
    /// What Xcode made, resolved and sorted.
    let made: [String]
    /// Whether the location holds anything else, which stays.
    let holdsOthers: Bool
    /// The folders among those. Hidden ones, links and files aren't listed.
    let unrecognized: [UnrecognizedFolder]

    /// The names Xcode's own build settings and frameworks give the caches
    /// it keeps at the top of DerivedData, or of the folder given to
    /// `xcodebuild -derivedDataPath`.
    private static let sharedCaches: Set = [
        CompilationCacheScanner.folderName,
        "ModuleCache.noindex",
        "SDKExplicitPrecompiledModules",
        "SDKStatCaches.noindex",
        "SymbolCache.noindex",
    ]

    /// Sorts what `folder`, resolved, holds.
    init(_ folder: String, in context: ScanContext) {
        let entries = context.files.childNames(folder).filter { $0 != ".DS_Store" }.sortedBytewise()
        var made: [String] = []
        var unrecognized: [UnrecognizedFolder] = []
        for name in entries {
            let entry = "\(folder)/\(name)"
            let isXcodes = Self.sharedCaches.contains(name) || Self.isBuildFolder(entry, files: context.files)
            guard context.policy.stillSafe(entry) else {
                continue
            }

            if isXcodes {
                made.append(entry)
            } else if !name.hasPrefix(".") {
                let isRepository = context.files.isRepository(entry)
                unrecognized.append(UnrecognizedFolder(path: entry, isRepository: isRepository))
            }
        }
        self.made = made
        self.unrecognized = unrecognized
        self.holdsOthers = made.count < entries.count
    }

    /// Whether `entry` is a project's build folder. Its `info.plist` says so,
    /// but `xcodebuild -derivedDataPath .` leaves the same one in the
    /// project's own folder, so one that holds its workspace or a repository
    /// isn't. The file still names the old workspace once that folder is
    /// renamed or copied, so its name or all it holds has to be Xcode's too.
    /// Without the file, both do.
    private static func isBuildFolder(_ entry: String, files: any FileSystemAccess) -> Bool {
        guard let project = DerivedDataScanner.project(at: entry, kilobytes: 0, files: files) else {
            return self.hasXcodesName(entry) && self.holdsOnlyXcodes(entry, files: files)
        }
        guard self.hasXcodesName(entry) || self.holdsOnlyXcodes(entry, or: self.sharedCaches, files: files) else {
            return false
        }

        // Its parent's real path says as much once the workspace is gone.
        let workspace = FileSystem.physicalDirectory(project.workspacePath)
            ?? FileSystem.physicalDirectory(FileSystem.dirname(project.workspacePath))
            ?? project.workspacePath
        return !"\(workspace)/".hasBytePrefix("\(entry)/") && !files.isRepository(entry)
    }

    /// Whether it is called what Xcode calls a project's folder: the
    /// project's name, a hyphen and 28 lowercase letters made from its path.
    private static func hasXcodesName(_ entry: String) -> Bool {
        let name = FileSystem.basename(entry).utf8
        let letters = name.suffix(28)
        return letters.count == 28 && letters.allSatisfy { (UInt8(ascii: "a")...UInt8(ascii: "z")).contains($0) }
            && name.count > 29 && name.dropLast(28).last == UInt8(ascii: "-")
    }

    /// Whether it holds something, and at its top only what Xcode puts
    /// there. Not when its names can't all be read. When Xcode only resolves
    /// packages or lists schemes, it leaves `Logs` and `SourcePackages`, and no
    /// `info.plist`.
    /// - Parameter caches: what else it may hold, for a folder given to
    ///   `xcodebuild -derivedDataPath`, which has the shared caches in it.
    private static func holdsOnlyXcodes(
        _ entry: String,
        or caches: Set<String> = [],
        files: any FileSystemAccess,
    ) -> Bool {
        let xcodes = caches.union([
            "Build", "Index.noindex", "Logs", "SourcePackages", "TextIndex", "info.plist", "scm.plist",
        ])
        let listing = files.listing(entry)
        let names = listing.names.filter { $0 != ".DS_Store" }
        return listing.isWhole && !names.isEmpty && xcodes.isSuperset(of: names)
    }
}
