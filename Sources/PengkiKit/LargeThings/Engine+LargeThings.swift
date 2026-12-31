extension Engine {
    /// Looks for what is big beside what Pengki lists: files, apps and folders
    /// in the home folder, the applications folders and Library. It only
    /// reads, and never makes macOS ask for a permission. Nil when the task
    /// was cancelled.
    /// - Parameter listed: the folders Pengki lists already, resolved.
    public func largeThings(besides listed: Set<String>) async -> LargeThings? {
        await LargeThingsSearch(
            places: self.largeThingsPlaces,
            minimumKilobytes: self.config.largeThingKilobytes,
            hasFullDiskAccess: FullDiskAccess(library: self.config.libraryDirectory).isGiven,
        ).find(besides: listed)
    }

    /// Where it looks, and which folders there are only places, resolved.
    var largeThingsPlaces: LargeThingsPlaces {
        LargeThingsPlaces(
            home: self.policy.homeReal,
            applications: self.config.applicationsDirectories.compactMap(FileSystem.physicalDirectory),
            library: FileSystem.physicalDirectory(self.config.libraryDirectory) ?? self.config.libraryDirectory,
        )
    }
}
