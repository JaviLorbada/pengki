extension Engine {
    /// Looks for what is big beside what Pengki lists: files, apps and folders
    /// in the home folder, the applications folders and Library. It only
    /// reads, and never makes macOS ask for a permission. Nil when the task
    /// was cancelled.
    /// - Parameter listed: the folders Pengki lists already, resolved.
    public func largeThings(besides listed: Set<String>) async -> LargeThings? {
        let search = LargeThingsSearch(
            places: self.largeThingsPlaces,
            minimumKilobytes: self.config.largeThingKilobytes,
            hasFullDiskAccess: FullDiskAccess(library: self.config.libraryDirectory).isGiven,
        )
        guard let found = await search.find(besides: listed) else {
            return nil
        }

        return LargeThings(things: found.things, missed: found.missed + self.closedApplications(besides: found.missed))
    }

    private var applicationsFolders: [String] {
        self.config.applicationsDirectories.map(self.policy.expandTilde)
    }

    /// The applications folders that are there but can't be entered, so they
    /// have no walk to say so. One in a folder `missed` already goes unsaid.
    private func closedApplications(besides missed: [MissedFolder]) -> [MissedFolder] {
        Set(self.applicationsFolders)
            .filter { FileSystem.physicalDirectory($0) == nil && FileSystem.isClosedFolder($0) }
            .map { folder in
                let parent = FileSystem.dirname(folder)
                return "\(FileSystem.physicalDirectory(parent) ?? parent)/\(FileSystem.basename(folder))"
            }
            .filter { folder in !missed.contains { "\(folder)/".hasBytePrefix("\($0.path)/") } }
            .map { MissedFolder(path: $0, reason: .refused) }
    }

    /// Where it looks, and which folders there are only places, resolved.
    var largeThingsPlaces: LargeThingsPlaces {
        LargeThingsPlaces(
            home: self.policy.homeReal,
            applications: self.applicationsFolders.compactMap(FileSystem.physicalDirectory),
            library: FileSystem.physicalDirectory(self.config.libraryDirectory) ?? self.config.libraryDirectory,
        )
    }
}
