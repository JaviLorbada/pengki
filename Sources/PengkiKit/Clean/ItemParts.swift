/// A part of an item that can be cleaned on its own: one of its folders, or
/// in DerivedData a shared cache or the rest.
public enum ItemPart: Hashable, Sendable {
    /// DerivedData's compilation cache, shared by every project.
    case compilationCache
    /// DerivedData's module cache, shared by every project.
    case moduleCache
    /// A folder: a project's inside DerivedData, or one of an item's own,
    /// such as a `.build` folder.
    case folder(String)
    /// The rest of DerivedData: neither a shared cache nor a project.
    case other

    /// Whether Xcode has to be closed to clean it from `item`. The shared
    /// caches serve every project, and what the rest holds is unknown; a
    /// project's folder can go while Xcode works on another, and any other
    /// folder needs Xcode closed only when its whole item does.
    public func needsXcodeClosed(in item: Item) -> Bool {
        guard case .folder = self else {
            return true
        }

        return item != .derivedData && item.needsXcodeClosed
    }
}

extension DerivedDataBreakdown {
    /// What cleaning `part` frees. The rest's loose files stay, so they
    /// aren't in it.
    public func kilobytes(of part: ItemPart) -> Int64 {
        switch part {
        case .compilationCache:
            self.compilationCacheKilobytes
        case .moduleCache:
            self.moduleCacheKilobytes
        case let .folder(folder):
            self.projects.first { $0.folder == folder }?.kilobytes ?? self.otherFolders?[folder] ?? 0
        case .other:
            self.otherFolders?.values.reduce(0, +) ?? self.otherKilobytes
        }
    }

    /// The breakdown once `parts` are gone.
    public func removing(_ parts: Set<ItemPart>) -> DerivedDataBreakdown {
        var result = self
        for part in parts {
            switch part {
            case .compilationCache:
                result.compilationCacheKilobytes = 0
            case .moduleCache:
                result.moduleCacheKilobytes = 0
            case let .folder(folder):
                result.projects.removeAll { $0.folder == folder }
                result.otherKilobytes -= result.otherFolders?.removeValue(forKey: folder) ?? 0
            case .other:
                result.otherKilobytes -= result.kilobytes(of: .other)
                result.otherFolders = result.otherFolders.map { _ in [:] }
            }
        }
        return result
    }

    /// The breakdown with `parts` back as `original` measured them.
    public func restoring(_ parts: Set<ItemPart>, from original: DerivedDataBreakdown) -> DerivedDataBreakdown {
        var result = self
        for part in parts {
            switch part {
            case .compilationCache:
                result.compilationCacheKilobytes = original.compilationCacheKilobytes
            case .moduleCache:
                result.moduleCacheKilobytes = original.moduleCacheKilobytes
            case let .folder(folder):
                if let project = original.projects.first(where: { $0.folder == folder }),
                   !result.projects.contains(where: { $0.folder == folder })
                {
                    result.projects.append(project)
                } else if let kilobytes = original.otherFolders?[folder], result.otherFolders?[folder] == nil {
                    result.otherKilobytes += kilobytes
                    result.otherFolders = (result.otherFolders ?? [:]).merging([folder: kilobytes]) { _, new in new }
                }
            case .other:
                result.otherKilobytes = original.otherKilobytes
                result.otherFolders = original.otherFolders
            }
        }
        result.projects = DerivedDataScanner.sorted(result.projects)
        return result
    }
}

extension ItemResult {
    /// What a part takes: from DerivedData's breakdown, or the folder's own
    /// size when the scan measured each folder, or it is an uncounted one.
    public func kilobytes(of part: ItemPart) -> Int64 {
        if let derivedData {
            return derivedData.kilobytes(of: part)
        }
        guard case let .folder(path) = part else {
            return 0
        }

        return self.folderKilobytes?[path] ?? self.uncountedFolder(path)?.kilobytes ?? 0
    }

    /// What `parts` take of `kilobytes`, in which an uncounted folder isn't.
    public func countedKilobytes(of parts: some Sequence<ItemPart>) -> Int64 {
        parts.reduce(0) { $0 + (self.isUncounted($1) ? 0 : self.kilobytes(of: $1)) }
    }

    /// `part` as the inspector lists it: a folder in DerivedData that isn't a
    /// project's is a shared cache or in its rest.
    public func listed(_ part: ItemPart) -> ItemPart {
        guard case let .folder(path) = part, let derivedData else {
            return part
        }

        return switch FileSystem.basename(path) {
        case CompilationCacheScanner.folderName:
            .compilationCache
        case "ModuleCache.noindex":
            .moduleCache
        default:
            derivedData.projects.contains { $0.folder.bytesEqual(path) } ? part : .other
        }
    }

    /// Every part a clean of the whole item takes. In a custom DerivedData
    /// location, what the breakdown sums as other is a part a folder, since
    /// one can go and another stay.
    public var parts: [ItemPart] {
        guard let derivedData else {
            return self.paths.map { .folder($0) }
        }

        let other = self.folderKilobytes == nil ? [.other] : self.folders(of: .other).map { ItemPart.folder($0) }
        return [.compilationCache, .moduleCache] + other + derivedData.projects.map { .folder($0.folder) }
    }

    /// The result without the parts whose folders were all among `gone`.
    public func removing(gone: [String]) -> ItemResult {
        self.removing(Set(self.parts.filter { self.isGone($0, among: gone) }))
    }

    /// Whether all of `part`'s folders are among `gone`.
    public func isGone(_ part: ItemPart, among gone: [String]) -> Bool {
        let folders = self.folders(of: part)
        return !folders.isEmpty && folders.allSatisfy { folder in gone.contains { $0.bytesEqual(folder) } }
    }

    /// The result once the whole item is gone, DerivedData's loose files too.
    public var emptied: ItemResult {
        var result = self.removing(Set(self.parts))
        result.kilobytes = 0
        result.derivedData = self.derivedData.map { _ in DerivedDataBreakdown() }
        return result
    }

    /// `paths` and the folders that don't count: each can be picked by itself.
    public var listedPaths: [String] {
        self.paths + (self.uncounted ?? []).map(\.path)
    }

    /// The folder at `path`, when it is one that doesn't count.
    public func uncountedFolder(_ path: String) -> UncountedFolder? {
        self.uncounted?.first { $0.path.bytesEqual(path) }
    }

    /// Whether `part` is one of those.
    public func isUncounted(_ part: ItemPart) -> Bool {
        guard case let .folder(path) = part else {
            return false
        }

        return self.uncountedFolder(path) != nil
    }

    /// Whether `part` is still one to pick. A folder may have gone since; the
    /// shared caches and the rest of DerivedData are always there.
    public func lists(_ part: ItemPart) -> Bool {
        guard case .folder = part else {
            return true
        }

        return self.parts.contains(part) || self.isUncounted(part)
    }

    /// The Xcode archives in `part`, when it is a folder.
    public func archives(in part: ItemPart) -> [XcodeArchive] {
        guard case let .folder(path) = part else {
            return []
        }

        return self.uncountedFolder(path)?.archives ?? []
    }

    /// Whether `part` is a folder with an Xcode archive, which only goes to the
    /// Trash.
    public func holdsArchive(_ part: ItemPart) -> Bool {
        !self.archives(in: part).isEmpty
    }

    /// The kept folder at `path`, an uncounted one with a git repository too.
    public func keptFolder(_ path: String) -> KeptFolder? {
        self.kept?.first { $0.path.bytesEqual(path) } ?? self.uncountedFolder(path)?.kept
    }

    /// Whether `part` is a folder with a git repository, which goes with it, or
    /// the rest of DerivedData with a kept one in it.
    public func keeps(_ part: ItemPart) -> Bool {
        !self.keptFolders(in: part).isEmpty
    }

    /// The kept folders `part` takes: itself, or the ones in the rest of
    /// DerivedData.
    public func keptFolders(in part: ItemPart) -> [KeptFolder] {
        guard case let .folder(path) = part else {
            return (self.kept ?? []).filter { self.listed(.folder($0.path)) == part }
        }

        return self.keptFolder(path).map { [$0] } ?? []
    }

    /// Whether it is DerivedData as one folder, which has its parts inside
    /// it. Any other item, DerivedData in a custom location too, has them
    /// among its paths.
    var isOneFolder: Bool {
        self.item == .derivedData && self.folderKilobytes == nil
    }

    /// The ones among `listedPaths` that `part` is. None when DerivedData goes
    /// as one folder, whose parts are inside it.
    func folders(of part: ItemPart) -> [String] {
        if case let .folder(path) = part {
            return self.listedPaths.filter { $0.bytesEqual(path) }
        }
        guard self.derivedData != nil, self.folderKilobytes != nil else {
            return []
        }

        return self.paths.filter { self.listed(.folder($0)) == part }
    }

    /// The result once `parts` are gone, so the numbers drop without a scan.
    public func removing(_ parts: Set<ItemPart>) -> ItemResult {
        var result = self
        result.kilobytes -= self.countedKilobytes(of: parts)
        result.derivedData = self.derivedData?.removing(parts)
        let gone = parts.flatMap(self.keptFolders)
        result.kept?.removeAll(where: gone.contains)
        for path in parts.flatMap(self.folders) {
            result.paths.removeAll { $0.bytesEqual(path) }
            result.folderKilobytes?[path] = nil
            result.folderLastModified?[path] = nil
            result.worktrees?[path] = nil
            result.uncounted?.removeAll { $0.path.bytesEqual(path) }
        }
        if let changes = result.folderLastModified {
            result.lastModified = changes.values.max()
        }
        return result
    }

    /// The result with `parts` back as `before` measured them.
    public func restoring(_ parts: Set<ItemPart>, from before: ItemResult) -> ItemResult {
        var result = self
        result.kilobytes += before.countedKilobytes(of: parts)
        if let derivedData, let original = before.derivedData {
            result.derivedData = derivedData.restoring(parts, from: original)
        }
        for path in parts.flatMap(before.folders) where result.folders(of: .folder(path)).isEmpty {
            if let folder = before.uncountedFolder(path) {
                let uncounted = (result.uncounted ?? []) + [folder]
                result.uncounted = uncounted.sorted { $0.path.utf8.lexicographicallyPrecedes($1.path.utf8) }
            } else {
                result.paths.append(path)
                result.folderKilobytes?[path] = before.folderKilobytes?[path]
                result.folderLastModified?[path] = before.folderLastModified?[path]
            }
            if let worktree = before.worktrees?[path] {
                result.worktrees = (result.worktrees ?? [:]).merging([path: worktree]) { _, new in new }
            }
        }
        if let changes = result.folderLastModified {
            result.lastModified = changes.values.max()
        }
        result.paths = result.paths.sortedBytewise()
        // An uncounted one that is back has its repository with it.
        for folder in parts.flatMap(before.keptFolders) where result.keptFolder(folder.path) == nil {
            let kept = (result.kept ?? []) + [folder]
            result.kept = kept.sorted { $0.path.utf8.lexicographicallyPrecedes($1.path.utf8) }
        }
        return result
    }
}

/// What cleaning parts of an item did.
public struct PartsCleanOutcome: Sendable {
    public var outcome: CleanOutcome
    /// The folders each part was cleaned through. The rest of DerivedData is a
    /// part a folder, since one can go and another stay.
    public var paths: [ItemPart: [String]]

    init(outcome: CleanOutcome, paths: [ItemPart: [String]]) {
        self.outcome = outcome
        self.paths = paths
    }

    /// A clean of the whole of `result` that took some of its folders and
    /// left others, skipped, failed or not counted, part by part; nil when it
    /// left none, or took none.
    public init?(_ outcome: CleanOutcome, of result: ItemResult) {
        let left = outcome.skipped + outcome.failed + (result.uncounted ?? []).map(\.path)
        guard !outcome.removed.isEmpty, !left.isEmpty else {
            return nil
        }

        if let parts = outcome.parts {
            self.init(outcome: outcome, paths: parts)
        } else if result.folderKilobytes != nil {
            self.init(whole: outcome, of: result)
        } else {
            return nil
        }
    }

    /// A clean of the whole of `result`, whose folders were measured one by
    /// one, part by part.
    public init(whole outcome: CleanOutcome, of result: ItemResult) {
        let paths = Dictionary(result.parts.map { ($0, result.folders(of: $0)) }) { first, _ in first }
        self.init(outcome: outcome, paths: paths.filter { !$0.value.isEmpty })
    }

    /// The parts that went: none of their folders failed or was skipped, and
    /// not all were gone before. A folder that isn't one of the item's had none
    /// to go.
    public var cleaned: Set<ItemPart> {
        let kept = Set(self.outcome.failed + self.outcome.skipped)
        let cleaned = self.paths.filter { _, folders in
            !folders.isEmpty && !folders.contains(where: kept.contains)
        }
        return Set(cleaned.keys).subtracting(self.gone)
    }

    /// The parts whose folders were all gone before the clean.
    public var gone: Set<ItemPart> {
        let gone = Set(self.outcome.gone)
        return Set(self.paths.filter { _, folders in !folders.isEmpty && folders.allSatisfy(gone.contains) }.keys)
    }

    /// The cleaned parts a put back brought back whole.
    public func restored(by putBack: PutBackOutcome) -> Set<ItemPart> {
        let restored = Set(putBack.restored)
        let removed = Set(self.outcome.removed.map(\.original))
        return self.cleaned.filter { part in
            self.paths[part, default: []].filter(removed.contains).allSatisfy(restored.contains)
        }
    }

    /// What is still in the Trash after `putBack`, to put back later; nil
    /// when all of it came back.
    public func left(after putBack: PutBackOutcome) -> PartsCleanOutcome? {
        var left = self
        left.outcome.removed.removeAll { putBack.restored.contains($0.original) }
        guard !left.outcome.removed.isEmpty else {
            return nil
        }

        let restored = self.restored(by: putBack)
        left.paths = self.paths.filter { !restored.contains($0.key) }
        return left
    }

    /// This clean with what `earlier`, of the same item, still has in the
    /// Trash, to put back at once. Both must be of one scan: then they are of
    /// one DerivedData, and no folder is in both, since one that went is off
    /// the item's result.
    public func including(_ earlier: PartsCleanOutcome) -> PartsCleanOutcome {
        let cleaned = earlier.cleaned
        var both = self
        both.outcome.removed = earlier.outcome.removed + self.outcome.removed
        both.paths.merge(earlier.paths.filter { cleaned.contains($0.key) }) { own, _ in own }
        return both
    }
}

extension Engine {
    /// The name of a program at work in each of `folders` right now, by
    /// folder; none for one without, as far as Pengki can tell.
    public func programs(in folders: [String]) async -> [String: String] {
        await tools.openFiles.programs(in: folders)
    }

    /// Cleans DerivedData part by part when it would go as one folder, but
    /// one in it has to stay; nil when none does. It stays whole when the
    /// folders in it can't all be listed, and so not asked about.
    func cleanAroundKept(
        _ result: ItemResult,
        mode: CleanMode,
        progress: (@Sendable (DeleteProgress) -> Void)?,
    ) async -> CleanOutcome? {
        guard result.isOneFolder, let folder = result.paths.first else {
            return nil
        }

        let listing = dependencies.files.listing(folder)
        guard listing.isWhole || !config.keepsFoldersWithRepositories else {
            var outcome = CleanOutcome(item: result.item, mode: mode)
            outcome.skipped = [folder]
            outcome.warnings = [policy.unsearched(folder)]
            return outcome
        }

        var kept: [(path: String, warning: String)] = []
        for path in listing.names.sortedBytewise().map({ "\(folder)/\($0)" }) {
            if let warning = await self.reasonToKeep(path, of: result) {
                kept.append((path, warning))
            }
        }
        guard !kept.isEmpty else {
            return nil
        }

        // The caches aren't always there, and what isn't can't go.
        let parts = result.parts.filter { $0 == .other || result.kilobytes(of: $0) > 0 }
        let some = await self.clean(Set(parts), of: result, mode: mode, progress: progress)
        var outcome = some.outcome
        outcome.parts = some.paths
        // One made since the scan is no part of it, so nothing said it stays.
        for (path, warning) in kept where !some.paths.values.contains(where: { $0.contains(path) }) {
            outcome.skipped.append(path)
            outcome.warnings.append(warning)
        }
        return outcome
    }

    /// Cleans some parts of a scanned item: some of its folders, or parts of
    /// DerivedData. Each part's folders go as a whole item's do, checked
    /// with the policy right before. A folder that isn't one of the item's,
    /// or for DerivedData as one folder directly inside it, is left alone. An
    /// uncounted one goes: whoever picked it was told why it isn't counted. With
    /// one that holds an Xcode archive among them, all go to the Trash.
    public func clean(
        _ parts: Set<ItemPart>,
        of result: ItemResult,
        mode: CleanMode,
        progress: (@Sendable (DeleteProgress) -> Void)? = nil,
    ) async -> PartsCleanOutcome {
        let mode: CleanMode = parts.contains(where: result.holdsArchive) ? .trash : mode
        let paths = self.paths(of: parts, in: result)
        var partial = result
        partial.paths = paths.values.flatMap(\.self).sortedBytewise()
        // In DerivedData as one folder, only its breakdown has their sizes. A
        // folder it doesn't know is 0 there, which isn't a size.
        partial.folderKilobytes = result.folderKilobytes ?? Dictionary(paths.flatMap { part, folders in
            folders.map { ($0, result.kilobytes(of: part)) }.filter { $0.1 > 0 }
        }) { first, _ in first }
        let others = Set(paths.filter { result.listed($0.key) == .other }.values.flatMap(\.self))
        var outcome = await self.clean(partial, others: OtherFolders(others), mode: mode, progress: progress)
        outcome.partsFolder = result.isOneFolder ? result.paths.first : nil
        return PartsCleanOutcome(outcome: outcome, paths: paths)
    }

    func paths(of parts: Set<ItemPart>, in result: ItemResult) -> [ItemPart: [String]] {
        guard let first = result.paths.first ?? result.uncounted?.first?.path else {
            return [:]
        }

        let isOneFolder = result.isOneFolder
        let isInside = { (path: String) in FileSystem.dirname(path).bytesEqual(first) && !path.bytesEqual(first) }
        var paths: [ItemPart: [String]] = [:]
        for part in parts {
            switch part {
            case .other:
                // Only what the scan measured: a folder made since may be a
                // project's, before Xcode writes the file that says so.
                let measured = result.derivedData?.otherFolders?.keys.filter { isInside($0) }
                    ?? DerivedDataScanner.otherEntries(of: first, files: dependencies.files)
                for folder in isOneFolder ? measured : result.folders(of: .other) {
                    paths[.folder(folder)] = [folder]
                }
            case _ where !isOneFolder:
                paths[part] = result.folders(of: part)
            case let .folder(path):
                paths[part] = isInside(path) ? [path] : []
            case .compilationCache:
                paths[part] = ["\(first)/\(CompilationCacheScanner.folderName)"]
            case .moduleCache:
                paths[part] = ["\(first)/ModuleCache.noindex"]
            }
        }
        return paths
    }
}
