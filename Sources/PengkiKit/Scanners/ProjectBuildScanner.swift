extension UncountedFolder {
    /// The folder at `path`, as measured; nil when it counts.
    fileprivate init?(path: String, _ measurement: Measurement) {
        guard measurement.recentChange != nil || !measurement.archives.isEmpty else {
            return nil
        }

        self.init(
            path: path,
            kilobytes: measurement.kilobytes,
            lastChange: measurement.recentChange,
            repository: measurement.repository,
            archives: measurement.archives.map { XcodeArchive(at: $0) },
        )
    }
}

/// Build folders in the project folders, and in the git worktrees outside
/// them: `.build` next to a `Package.swift`, `build` folders Xcode wrote,
/// `build` folders next to a Gradle file, and other languages' folders next
/// to their project's file. Each is listed only when git provably tracks
/// nothing in it, and it provably holds no git repository and no Xcode archive.
public struct ProjectBuildScanner: KeepingScanner {
    public let item: Item
    let folderName: String
    let describe: String
    let qualifies: @Sendable (String) -> Bool
    /// Finds a git repository or an Xcode archive that keeps the folder.
    let repositories: RepositorySearch

    public func location(in context: ScanContext) async -> String {
        "\(self.describe), in project folders" + (context.config.searchesWorktrees ? " and worktrees" : "")
    }

    /// Those in the project folders. One in a worktree is listed only once
    /// `scan` has seen that nothing in it changed for a `QuietTime`.
    public func collect(in context: ScanContext) async -> [String] {
        let (found, finding) = AsyncStream.makeStream(of: String.self)
        await self.list(context.projects, in: context, to: finding)
        return await found.reduce(into: []) { $0.append($1) }
    }

    /// Lists and measures, the project folders first and then the worktrees
    /// outside them. A folder holding a git repository is kept, with its size:
    /// left out with a warning, or for the app listed with the others. One
    /// holding an Xcode archive, or in a worktree and changed in the last
    /// `QuietTime`, is left out with a warning, or for the app listed apart from
    /// the others. One that couldn't be looked all through, which may hold
    /// anything, is always left out with a warning.
    public func scan(in context: ScanContext, progress: @escaping @Sendable (Int64) -> Void) async -> ItemResult {
        let search = context.config.keepsFoldersWithRepositories ? self.repositories : nil
        var measured = await self.measure(context.projects, search: search, in: context, progress: progress)
        let worktrees = await context.worktreeSearch()
        var names: [String: String]?
        if let worktrees {
            let counted = measured.reduce(0) { $0 + ($1.measurement.isKept ? 0 : $1.measurement.kilobytes) } * 1024
            let search = self.repositories.forWorktree(now: context.clock.now())
            let found = await self.measure(worktrees.folders, search: search, in: context) { progress(counted + $0) }
            names = found.reduce(into: [:]) { $0[$1.path] = worktrees.worktree(of: $1.path) }
            measured += found
        }
        measured.sort { $0.path.utf8.lexicographicallyPrecedes($1.path.utf8) }
        let uncounted = measured.compactMap { UncountedFolder(path: $0.path, $0.measurement) }
        measured.removeAll { $0.measurement.recentChange != nil || !$0.measurement.archives.isEmpty }
        let folders = measured.map(\.path)
        let sizes = measured.map(\.measurement)
        let kept = measured.compactMap { folder, measurement in
            measurement.repository.map {
                KeptFolder(path: folder, repository: $0, kilobytes: measurement.kilobytes)
            }
        }
        let missed = context.projects.hasMissedFolders || worktrees?.hasMissedFolders ?? false
        if context.config.listsKeptFolders {
            var result = await self.result(
                folders,
                measured: sizes,
                mayMissFolders: missed,
                kept: kept,
                worktrees: names,
                in: context,
            )
            result.uncounted = uncounted
            return result
        }
        for folder in kept {
            context.warn(self.warning(folder, policy: context.policy))
        }
        let listed = measured.filter { $0.1.repository == nil }
        return await self.result(
            listed.map(\.0),
            measured: listed.map(\.1),
            mayMissFolders: missed,
            kept: kept,
            worktrees: names,
            in: context,
        )
    }

    /// Measures what `folders` finds, one walk per folder, each as soon as
    /// it's found, so the count climbs while the search goes on. Warns of those
    /// left out whoever scans, and leaves them out.
    private func measure(
        _ folders: ProjectSearch,
        search: RepositorySearch?,
        in context: ScanContext,
        progress: @escaping @Sendable (Int64) -> Void,
    ) async -> [(path: String, measurement: Measurement)] {
        let (found, finding) = AsyncStream.makeStream(of: String.self)
        async let listing: Void = self.list(folders, in: context, to: finding)
        let measured = await context.measure(found, search: search, progress: progress)
            .sorted { $0.path.utf8.lexicographicallyPrecedes($1.path.utf8) }
        await listing
        return measured.filter { folder, measurement in
            guard let warning = self.warning(folder, measurement, in: context) else {
                return true
            }

            context.warn(warning)
            return false
        }
    }

    /// Hands over each folder the search finds that the item lists, once git
    /// has answered for it, in the order the search finds them, each once.
    private func list(
        _ folders: ProjectSearch,
        in context: ScanContext,
        to finding: AsyncStream<String>.Continuation,
    ) async {
        var listed = Set<[UInt8]>()
        for await folder in await folders.folders(named: self.folderName) {
            guard let real = context.policy.safePath(folder), qualifies(real) else {
                continue
            }

            let untracked = await GitTracking.isUntracked(
                real,
                environment: context.config.environment,
                git: context.tools.git,
                policy: context.policy,
                warn: context.warn,
            )
            // Bytes, as `sort -u` compares them.
            if untracked, listed.insert(Array(real.utf8)).inserted, context.holdsNoDisk(real) {
                finding.yield(real)
            }
        }
        finding.finish()
    }

    /// Without the file it comes back from, `folder` may hold what no build
    /// makes again. That file may only be out of reach, so the words fit both.
    func reasonItChanged(_ folder: String, policy: PathPolicy) -> String? {
        self.qualifies(folder)
            ? nil
            : "Skipped \(policy.tilde(folder)): Pengki can't find what makes it a build folder any more."
    }

    /// Asks again what the scan asked about a folder it listed, right before
    /// it goes: the warning that says why it stays, or nil. A repository in a
    /// folder the scan said holds one doesn't keep it, since whoever cleans
    /// it was told, and nor does an archive it named. One made since does, at
    /// the same path too, or not having looked all through it. One in a worktree
    /// also has to have been left alone for a `QuietTime`, unless the scan said
    /// it hadn't been: whoever cleans that one was told.
    func reasonToKeep(
        _ folder: String,
        of result: ItemResult,
        config: ScanConfig,
        dependencies: Dependencies,
        policy: PathPolicy,
    ) async -> String? {
        // One may have taken the folder's place, or be in a scan saved by a Pengki that listed them.
        switch RepositoryFolder(path: folder).isLinkedWorktree {
        case true?:
            return "Skipped \(policy.tilde(folder)): it is a git worktree."
        case nil:
            return GuardedFolder.unreadGit(folder).warning(policy: policy)
        case false?:
            break
        }

        var warning: String?
        let untracked = await GitTracking.isUntracked(
            folder,
            environment: config.environment,
            git: dependencies.tools.git,
            policy: policy,
            warn: { warning = $0 },
        )
        guard untracked else {
            return warning ?? "Skipped \(policy.tilde(folder)): git tracks files in it."
        }

        // After git's answer, so a build that starts while it is asked is seen.
        let uncounted = result.uncountedFolder(folder)
        let isInWorktree = result.worktrees?[folder] != nil
        let search = isInWorktree && uncounted?.lastChange == nil
            ? self.repositories.forWorktree(now: dependencies.clock.now())
            : self.repositories
        let reasons = await search.reasonsToKeep(folder)
        if reasons.hasChanged {
            return self.changedWarning(folder, policy: policy)
        }
        let told = uncounted?.archives ?? []
        if let archive = reasons.archives.first(where: { !XcodeArchive(at: $0).isOne(of: told) }) {
            return self.warning(folder, holding: archive, policy: policy)
        }
        guard result.keptFolder(folder) == nil, let repository = reasons.repository else {
            return reasons.sawAll ? nil : self.unsearchedWarning(folder, policy: policy)
        }

        let kilobytes = result.folderKilobytes?[folder] ?? 0
        return self.warning(KeptFolder(path: folder, repository: repository, kilobytes: kilobytes), policy: policy)
    }

    /// Why a folder holding a git repository is kept.
    func warning(_ folder: KeptFolder, policy: PathPolicy) -> String {
        let reason = folder.repositoryInside.map { "it holds a git repository, \($0)" } ?? "it is a git repository"
        return "Skipped \(policy.tilde(folder.path)): \(reason)."
    }

    /// Why a measured folder is left out whoever scans: nil for one that
    /// isn't, or that is kept for its git repository.
    private func warning(_ folder: String, _ measurement: Measurement, in context: ScanContext) -> String? {
        // The app would list it.
        if measurement.recentChange != nil, !context.config.listsKeptFolders {
            return self.changedWarning(folder, policy: context.policy)
        }
        // The app would list this one too.
        if let archive = measurement.archives.first, !context.config.listsKeptFolders {
            return self.warning(folder, holding: archive, policy: context.policy)
        }
        // A repository keeps it from pengki. The app would list it.
        let isKept = measurement.repository != nil && !context.config.listsKeptFolders
        return measurement.searchedAll || isKept ? nil : self.unsearchedWarning(folder, policy: context.policy)
    }

    /// Why a folder that couldn't be read whole is kept.
    private func unsearchedWarning(_ folder: String, policy: PathPolicy) -> String {
        "Skipped \(policy.tilde(folder)): Pengki couldn't look all through it for a git repository or an Xcode archive."
    }

    /// Why a worktree's folder that changed too recently is kept.
    private func changedWarning(_ folder: String, policy: PathPolicy) -> String {
        "Skipped \(policy.tilde(folder)): it changed in the last \(QuietTime().text), so a build may be running in it."
    }

    /// Why a folder holding an Xcode archive is kept, and what to do about it.
    private func warning(_ folder: String, holding archive: String, policy: PathPolicy) -> String {
        let inside = archive.removingPrefix("\(folder)/")
        return "Skipped \(policy.tilde(folder)): it holds an Xcode archive, \(inside). "
            + "Move the archive out to clean this folder."
    }

    public static let swiftpm = ProjectBuildScanner(
        item: .swiftpmBuilds,
        folderName: ".build",
        describe: ".build next to a Package.swift",
        qualifies: beside("Package.swift"),
        repositories: RepositorySearch(skipsPackageClones: true),
    )

    public static let xcode = ProjectBuildScanner(
        item: .xcodeBuilds,
        folderName: "build",
        describe: "build with Xcode output next to a project or Package.swift",
        qualifies: isXcodeBuild,
        repositories: RepositorySearch(skipsPackageClones: true),
    )

    public static let gradle = ProjectBuildScanner(
        item: .gradleBuilds,
        folderName: "build",
        describe: "build next to a Gradle build file",
        qualifies: isGradleBuild,
        repositories: RepositorySearch(),
    )

    // Other languages' folders of installed packages and build output, each
    // next to the file it comes back from.

    public static let cocoapods = ProjectBuildScanner(
        item: .cocoapodsPods,
        folderName: "Pods",
        describe: "Pods next to a Podfile.lock",
        qualifies: beside("Podfile.lock"),
        repositories: RepositorySearch(),
    )

    public static let cargo = ProjectBuildScanner(
        item: .cargoBuilds,
        folderName: "target",
        describe: "target next to a Cargo.toml",
        qualifies: beside("Cargo.toml"),
        repositories: RepositorySearch(),
    )

    public static let nodeModules = ProjectBuildScanner(
        item: .nodeModules,
        folderName: "node_modules",
        describe: "node_modules next to a package.json",
        qualifies: beside("package.json"),
        repositories: RepositorySearch(),
    )

    /// Whether a file called `name` sits next to the folder.
    static func beside(_ name: String) -> @Sendable (String) -> Bool {
        { folder in FileSystem.isRegularFile("\(FileSystem.dirname(folder))/\(name)") }
    }

    static func isGradleBuild(_ folder: String) -> Bool {
        let parent = FileSystem.dirname(folder)
        return ["build.gradle", "build.gradle.kts", "settings.gradle", "settings.gradle.kts"]
            .contains { FileSystem.isRegularFile("\(parent)/\($0)") }
    }

    /// A build folder Xcode wrote (xcodebuild or the legacy build location): it
    /// sits next to a project, workspace or package, and holds Xcode's build
    /// output. A Gradle build folder never counts, so none is counted twice.
    static func isXcodeBuild(_ folder: String) -> Bool {
        if self.isGradleBuild(folder) {
            return false
        }
        let parent = FileSystem.dirname(folder)
        let besideProject = FileSystem.isRegularFile("\(parent)/Package.swift")
            || self.hasChild(parent, matching: ["*.xcodeproj", "*.xcworkspace"])
        return besideProject
            && self.hasChild(
                folder,
                matching: ["XCBuildData", "*.build", "EagerLinkingTBDs", "*-iphoneos", "*-iphonesimulator"],
            )
    }

    /// Whether any entry directly inside `folder`, of any kind, matches one of the patterns.
    static func hasChild(_ folder: String, matching patterns: [String]) -> Bool {
        FileSystem.childNames(folder).contains { name in
            patterns.contains { FileSystem.matches(name, pattern: $0) }
        }
    }
}
