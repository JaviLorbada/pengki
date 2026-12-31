import Foundation

/// Xcode's DerivedData, deleted as one folder, measured part by part. In a
/// custom location only what Xcode made goes, each folder on its own. So does
/// each folder of any when a project has the commits of a git worktree, made
/// from a clone of its packages: that one is kept.
public struct DerivedDataScanner: KeepingScanner {
    public let item = Item.derivedData

    /// The DerivedData folder, unresolved: Xcode's custom location when it is
    /// set to an absolute or `~` path, the default one otherwise.
    func directory(in context: ScanContext) async -> String {
        let custom = await context.tools.xcodeDefaults.customDerivedDataLocation()
        if custom.hasPrefix("/") || custom.utf8.first == UInt8(ascii: "~") {
            return context.policy.expandTilde(custom)
        }
        return self.defaultDirectory(in: context)
    }

    private func defaultDirectory(in context: ScanContext) -> String {
        "\(context.home)/Library/Developer/Xcode/DerivedData"
    }

    /// What `folder`, resolved, holds when it is a custom location to clean
    /// piece by piece; nil when the whole folder goes. A setting that names
    /// the default folder is no custom location.
    private func custom(_ folder: String, in context: ScanContext) -> CustomDerivedData? {
        let isDefault = context.policy.safePath(self.defaultDirectory(in: context))?.bytesEqual(folder) ?? false
        return isDefault || !context.config.keepsOthersInCustomDerivedData
            ? nil
            : CustomDerivedData(folder, in: context)
    }

    public func location(in context: ScanContext) async -> String {
        await context.policy.tilde(self.directory(in: context))
    }

    public func collect(in context: ScanContext) async -> [String] {
        guard let folder = await context.policy.safePath(self.directory(in: context)) else {
            return []
        }

        return self.custom(folder, in: context)?.made ?? [folder]
    }

    public func scan(in context: ScanContext, progress: @escaping @Sendable (Int64) -> Void) async -> ItemResult {
        let directory = await directory(in: context)
        let location = context.policy.tilde(directory)
        guard let folder = context.policy.safePath(directory) else {
            return ItemResult(item: self.item, paths: [], kilobytes: 0, location: location)
        }

        if let custom = self.custom(folder, in: context) {
            if custom.holdsOthers {
                context.warn(
                    "Skipped everything else in \(location), your custom DerivedData location: "
                        + "only what Xcode clearly made there is cleaned.",
                )
            }
            var result = await self.scan(
                KeptForWorktrees(custom.made.filter(context.holdsNoDisk), in: context),
                in: context,
                progress: progress,
            )
            result.unrecognized = await self.marked(custom.unrecognized, in: context)
            return result
        }

        guard context.holdsNoDisk(folder) else {
            return ItemResult(item: self.item, paths: [], kilobytes: 0, location: location)
        }

        // Measured entry by entry, once, for both the total and the breakdown.
        // The glob `* .[!.]*`: every entry except names starting with "..".
        let listing = context.files.listing(folder)
        guard listing.isWhole || !context.config.keepsFoldersWithRepositories else {
            context.warn(context.policy.unsearched(folder))
            return ItemResult(item: self.item, paths: [], kilobytes: 0, location: location)
        }

        let names = listing.names.filter { !$0.hasPrefix("..") }
        let entries = names.sortedBytewise().map { "\(folder)/\($0)" }
        let folders = KeptForWorktrees(entries, in: context)
        guard folders.listed.count == entries.count else {
            // One stays, so each other folder goes on its own.
            let others = folders.filter { Self.isRealFolder($0, files: context.files) }
            return await self.scan(others, in: context, progress: progress)
        }

        let (breakdown, measured) = await Self.breakdown(of: entries, context: context, progress: progress)
        return ItemResult(
            item: self.item,
            paths: [folder],
            kilobytes: breakdown.totalKilobytes,
            location: location,
            derivedData: breakdown,
            sizeKnown: measured.allSatisfy(\.readable),
            kept: folders.kept(measured),
            lastModified: measured.compactMap(\.lastModified).max(),
        )
    }

    /// Lists and measures each of `folders`, which go one by one.
    private func scan(
        _ folders: KeptForWorktrees,
        in context: ScanContext,
        progress: @escaping @Sendable (Int64) -> Void,
    ) async -> ItemResult {
        let (breakdown, measured) = await Self.breakdown(of: folders.listed, context: context, progress: progress)
        var result = await self.result(folders.listed, measured: measured, kept: folders.kept(measured), in: context)
        result.derivedData = breakdown
        return result
    }

    /// Asks again what the scan asked of `folder`, one of those in
    /// DerivedData, right before it goes. DerivedData as one folder is asked
    /// about by them.
    func reasonToKeep(
        _ folder: String,
        of result: ItemResult,
        config _: ScanConfig,
        dependencies: Dependencies,
        policy: PathPolicy,
    ) async -> String? {
        guard !result.isOneFolder || result.paths.first?.bytesEqual(folder) != true else {
            return nil
        }

        return CloneWorktrees(in: folder, files: dependencies.files)
            .reasonToKeep(folder, told: result.keptFolder(folder), policy: policy)
    }

    /// `folders`, each with why it is never cleaned, if it isn't.
    private func marked(_ folders: [UnrecognizedFolder], in context: ScanContext) async -> [UnrecognizedFolder] {
        let protected = ProtectedFolders(
            policy: context.policy,
            environment: context.config.environment,
            git: context.tools.git,
        )
        // All of them are directly in the location, so the same is around each.
        let around = folders.first.flatMap { protected.around($0.path) }
        var marked: [UnrecognizedFolder] = []
        // A cancelled scan's result is dropped, so nothing reads a short list.
        for folder in folders where !Task.isCancelled {
            let reason = await protected.reason(for: folder.path, around: around, levels: 2)
            marked.append(UnrecognizedFolder(
                path: folder.path,
                isRepository: folder.isRepository,
                protection: reason?.protection,
            ))
        }
        return marked
    }

    /// One part per entry of DerivedData: the shared compilation and module
    /// caches, a project folder when its `info.plist` names a workspace, other
    /// otherwise. With it, each entry's measurement.
    static func breakdown(
        of entries: [String],
        context: ScanContext,
        progress: @escaping @Sendable (Int64) -> Void,
    ) async -> (DerivedDataBreakdown, [Measurement]) {
        let measured = await context.measure(entries, progress: progress)

        var result = DerivedDataBreakdown()
        var projects: [DerivedDataProject] = []
        var otherFolders: [String: Int64] = [:]
        for (entry, measurement) in zip(entries, measured) {
            let kilobytes = measurement.kilobytes
            switch FileSystem.basename(entry) {
            case CompilationCacheScanner.folderName:
                result.compilationCacheKilobytes += kilobytes
            case "ModuleCache.noindex":
                result.moduleCacheKilobytes += kilobytes
            default:
                if let project = project(
                    at: entry,
                    kilobytes: kilobytes,
                    lastModified: measurement.lastModified,
                    files: context.files,
                ) {
                    projects.append(project)
                } else {
                    result.otherKilobytes += kilobytes
                    if self.isRealFolder(entry, files: context.files) {
                        otherFolders[entry] = kilobytes
                    }
                }
            }
        }

        result.projects = self.sorted(projects)
        result.otherFolders = otherFolders
        return (result, measured)
    }

    /// `sort -k1,1nr`: largest first, ties by the whole line in byte order.
    static func sorted(_ projects: [DerivedDataProject]) -> [DerivedDataProject] {
        projects.sorted { a, b in
            if a.kilobytes != b.kilobytes {
                return a.kilobytes > b.kilobytes
            }
            return "\(a.name)\t\(a.statusText)".utf8.lexicographicallyPrecedes("\(b.name)\t\(b.statusText)".utf8)
        }
    }

    /// The folders in `folder` that are neither a shared cache nor a project,
    /// which the breakdown sums as other. A loose file such as Finder's
    /// `.DS_Store`, or a link, stays: a clean takes only real folders.
    static func otherEntries(of folder: String, files: any FileSystemAccess) -> [String] {
        files.childNames(folder)
            .filter { !$0.hasPrefix("..") && $0 != "CompilationCache.noindex" && $0 != "ModuleCache.noindex" }
            .map { "\(folder)/\($0)" }
            .filter { self.isRealFolder($0, files: files) }
            .filter { self.project(at: $0, kilobytes: 0, files: files) == nil }
    }

    /// Whether `path` is a folder, and not a link to one.
    private static func isRealFolder(_ path: String, files: any FileSystemAccess) -> Bool {
        files.isDirectory(path) && !files.isSymlink(path)
    }

    static func project(
        at entry: String,
        kilobytes: Int64,
        lastModified: Date? = nil,
        files: any FileSystemAccess = LiveFileSystem(),
    ) -> DerivedDataProject? {
        let plist = PropertyList.dictionary(at: "\(entry)/info.plist")
        guard let workspace = plist?["WorkspacePath"] as? String, !workspace.isEmpty else {
            return nil
        }

        let status: DerivedDataProject.Status
        if files.exists(workspace) {
            let day = PropertyList.dayPrefix(plist?["LastAccessedDate"])
            status = .built(day ?? DayFormat.local(secondsSince1970: files.modificationTime(entry)))
        } else {
            status = .gone
        }
        return DerivedDataProject(
            name: self.projectName(workspace),
            status: status,
            kilobytes: kilobytes,
            folder: entry,
            workspacePath: workspace,
            lastModified: lastModified,
        )
    }

    /// `Folder/Project` from a workspace path such as `.../Folder/Project.xcodeproj`.
    static func projectName(_ workspacePath: String) -> String {
        let workspace = workspacePath.removingSuffix("/")
        let name = FileSystem.basename(workspace).removingSuffix(".xcodeproj")
        return "\(FileSystem.basename(FileSystem.dirname(workspace)))/\(name.removingSuffix(".xcworkspace"))"
    }
}

/// Reads plists the way `plutil -extract KEY raw` does for the keys Pengki needs.
enum PropertyList {
    static func dictionary(at path: String) -> [String: Any]? {
        guard let data = FileManager.default.contents(atPath: path) else {
            return nil
        }

        return unsafe (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any]
    }

    static func string(at path: String, key: String) -> String? {
        guard let value = dictionary(at: path)?[key] as? String, !value.isEmpty else {
            return nil
        }

        return value
    }

    /// The first ten characters `plutil` prints for a date or string value,
    /// or nil when there is no such value.
    static func dayPrefix(_ value: Any?) -> String? {
        let text: String
        switch value {
        case let date as Date:
            text = DayFormat.utc(date)
        case let string as String:
            text = string.prefixBytes(10)
        default:
            return nil
        }
        return text.isEmpty ? nil : text
    }
}
