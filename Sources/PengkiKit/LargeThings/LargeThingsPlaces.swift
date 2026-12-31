/// Where big things are looked for, and which folders are only places: people
/// know them by what is in them, so they are never a row themselves.
struct LargeThingsPlaces: Sendable {
    private let home: String
    /// The folders to look through. None is in another.
    let roots: [String]
    private let places: Set<String>
    /// What a person keeps in the cloud, though it is in Library.
    private let clouds: [String]
    /// The places apps keep their data in, beside the home's hidden folders.
    private let appData: [String]
    /// Apps' own stores without an extension that says so.
    let libraries: Set<String>

    /// - Parameter home: the home folder, resolved.
    init(home: String, applications: [String], library: String) {
        let inHome = { (names: [String]) in Set(names.map { "\(home)/\($0)" }) }
        self.home = home
        self.appData = ["\(home)/Library", library]
        self.clouds = ["\(home)/Library/CloudStorage", "\(home)/Library/Mobile Documents/com~apple~CloudDocs"]
        self.roots = [home] + applications.filter { !$0.hasBytePrefix("\(home)/") } + [library]
        self.places = Set(self.roots)
            .union(applications)
            .union(applications.map { "\($0)/Utilities" })
            .union(inHome([
                ".cache", ".local", ".local/share", "Applications", "Desktop", "Documents", "Downloads", "Library",
                "Library/Application Support", "Library/Caches", "Library/CloudStorage", "Library/Containers",
                "Library/Developer", "Library/Developer/Xcode", "Library/Developer/Xcode/UserData",
                "Library/Group Containers", "Library/Mobile Documents",
                "Library/Mobile Documents/com~apple~CloudDocs", "Movies", "Music", "Pictures", "Public",
            ]))
            .union(["Application Support", "Caches", "Developer"].map { "\(library)/\($0)" })
        self.libraries = inHome(["Library/Mail", "Library/Messages", "Library/Photos"])
    }

    /// Whether apps, not a person, fill what is at `path`: in Library, or in
    /// one of the home's hidden folders.
    func isAppData(_ path: String) -> Bool {
        guard !self.clouds.contains(where: { path.hasBytePrefix("\($0)/") }) else {
            return false
        }

        return path.hasBytePrefix("\(self.home)/.")
            || self.appData.contains { "\(path)/".hasBytePrefix("\($0)/") }
    }

    /// Whether `path` is only a place: one of `places`, or the folder of a
    /// cloud such as Dropbox, which has the account in its name.
    func isPlace(_ path: String) -> Bool {
        self.places.contains(path) || FileSystem.dirname(path) == "\(self.home)/Library/CloudStorage"
    }
}
