/// A DerivedData location chosen in Xcode's settings. It can be any folder,
/// one with projects in it too, so only what Xcode clearly made there is
/// cleaned: each project's build folder and the shared caches.
struct CustomDerivedData {
    /// What Xcode made, resolved and sorted.
    let made: [String]
    /// Whether the location holds anything else, which stays.
    let holdsOthers: Bool

    /// The names Xcode's own build settings and frameworks give the caches
    /// it keeps at the top of DerivedData.
    private let sharedCaches: Set = [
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
        for name in entries {
            let entry = "\(folder)/\(name)"
            let isXcodes = self.sharedCaches.contains(name) || Self.isBuildFolder(entry, files: context.files)
            if isXcodes, context.policy.stillSafe(entry) {
                made.append(entry)
            }
        }
        self.made = made
        self.holdsOthers = made.count < entries.count
    }

    /// Whether `entry` is a project's build folder. `xcodebuild
    /// -derivedDataPath .` leaves the same `info.plist` in the project's own
    /// folder, so one that holds its workspace or a repository isn't.
    private static func isBuildFolder(_ entry: String, files: any FileSystemAccess) -> Bool {
        guard let project = DerivedDataScanner.project(at: entry, kilobytes: 0, files: files) else {
            return false
        }

        // Its parent's real path says as much once the workspace is gone.
        let workspace = FileSystem.physicalDirectory(project.workspacePath)
            ?? FileSystem.physicalDirectory(FileSystem.dirname(project.workspacePath))
            ?? project.workspacePath
        return !"\(workspace)/".hasBytePrefix("\(entry)/") && !files.exists("\(entry)/.git")
    }
}
