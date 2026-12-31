/// The caches of package clones, SwiftPM's own and the ones Xcode's builds
/// share, each cleaned whole. One with the commits of a git worktree is kept:
/// left out with a warning, or for the app listed with the others.
struct PackageCacheScanner: KeepingScanner {
    /// Finds the caches.
    let folders: any Scanner

    var item: Item {
        self.folders.item
    }

    func location(in context: ScanContext) async -> String {
        await self.folders.location(in: context)
    }

    func collect(in context: ScanContext) async -> [String] {
        await self.folders.collect(in: context)
    }

    func scan(in context: ScanContext, progress: @escaping @Sendable (Int64) -> Void) async -> ItemResult {
        let paths = await self.collect(in: context).sortedUniqueBytewise().filter(context.holdsNoDisk)
        let caches = KeptForWorktrees(paths, in: context)
        let measured = await context.measure(caches.listed, progress: progress)
        return await self.result(caches.listed, measured: measured, kept: caches.kept(measured), in: context)
    }

    /// Asks again what the scan asked, right before the cache goes.
    func reasonToKeep(
        _ folder: String,
        of result: ItemResult,
        config _: ScanConfig,
        dependencies: Dependencies,
        policy: PathPolicy,
    ) async -> String? {
        CloneWorktrees(in: folder, files: dependencies.files)
            .reasonToKeep(folder, told: result.keptFolder(folder), policy: policy)
    }
}
