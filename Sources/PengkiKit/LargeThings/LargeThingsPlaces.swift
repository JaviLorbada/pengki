/// Where big things are looked for, and which folders are only places: people
/// know them by what is in them, so they are never a row themselves.
struct LargeThingsPlaces: Sendable {
    private let home: String
    /// The folders with apps that every account shares.
    private let applications: [String]
    /// The folders to look through. None is in another.
    let roots: [String]
    /// Never a row, and what `isPlace` asks.
    let places: Set<String>
    /// What is in it was removed already.
    let trash: String
    /// What a person keeps in the cloud, though it is in Library.
    private let clouds: [String]
    /// The places apps keep their data in, beside the home's hidden folders.
    private let appData: [String]
    /// Apps' own stores without an extension that says so.
    let libraries: Set<String>
    /// The one of those that macOS fills too, with what people share with you.
    let photos: String
    /// macOS asks before an app looks in these, or refuses it, unless the app
    /// has Full Disk Access.
    private let guarded: Set<String>

    /// - Parameter home: the home folder, resolved.
    init(home: String, applications: [String], library: String) {
        let inHome = { (names: [String]) in Set(names.map { "\(home)/\($0)" }) }
        self.home = home
        self.applications = applications
        self.trash = "\(home)/.Trash"
        self.appData = ["\(home)/Library", library]
        self.clouds = ["\(home)/Library/CloudStorage", "\(home)/Library/Mobile Documents/com~apple~CloudDocs"]
        let folders = [home] + applications + [library]
        var seen = Set<String>()
        self.roots = folders.filter { folder in
            seen.insert(folder).inserted && !folders.contains { folder.hasBytePrefix("\($0)/") }
        }
        self.places = Set(folders)
            .union(applications.map { "\($0)/Utilities" })
            .union(inHome([
                ".cache", ".local", ".local/share", "Applications", "Desktop", "Documents", "Downloads", "Library",
                "Library/Application Support", "Library/Caches", "Library/CloudStorage", "Library/Containers",
                "Library/Developer", "Library/Developer/Xcode", "Library/Developer/Xcode/UserData",
                "Library/Group Containers", "Library/Mobile Documents",
                "Library/Mobile Documents/com~apple~CloudDocs", "Movies", "Music", "Pictures", "Public",
            ]))
            .union(["Application Support", "Caches", "Developer"].map { "\(library)/\($0)" })
        self.photos = "\(home)/Library/Photos"
        self.libraries = inHome(["Library/Mail", "Library/Messages", "Library/Photos"])
        self.guarded = inHome([
            "Desktop", "Documents", "Downloads", "Library/Application Support/AddressBook",
            "Library/Application Support/CallHistoryDB", "Library/Application Support/FileProvider",
            "Library/Application Support/MobileSync", "Library/Application Support/com.apple.TCC", "Library/Biome",
            "Library/Calendars", "Library/CloudStorage", "Library/Containers", "Library/Cookies",
            "Library/Daemon Containers", "Library/Group Containers", "Library/HomeKit", "Library/IdentityServices",
            "Library/Mail", "Library/Messages", "Library/Metadata/CoreSpotlight", "Library/Mobile Documents",
            "Library/PersonalizationPortrait", "Library/Photos", "Library/Reminders", "Library/Safari",
            "Library/Sharing", "Library/Suggestions",
        ])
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

    /// The folder whose insides someone may remove that `path` is in: the
    /// home folder or an applications folder; nil when it is in none.
    func root(of path: String) -> String? {
        ([self.home] + self.applications).first { path.hasBytePrefix("\($0)/") }
    }

    /// Whether `path` is only a place: one of `places`, or the folder of a
    /// cloud such as Dropbox, which has the account in its name.
    func isPlace(_ path: String) -> Bool {
        self.places.contains(path) || FileSystem.dirname(path) == "\(self.home)/Library/CloudStorage"
    }

    /// Whether macOS guards the folder at `path`, called `name`. It guards a
    /// photo library wherever it is.
    func isGuarded(_ path: String, named name: String) -> Bool {
        self.guarded.contains(path) || name.lowercased().hasSuffix(".photoslibrary")
    }
}
