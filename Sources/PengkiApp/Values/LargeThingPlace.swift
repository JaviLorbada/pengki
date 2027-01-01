import Foundation

/// The folder a big thing is in, as people call it: "Documents/Clients",
/// "iCloud Drive", "Applications" or "Home folder".
struct LargeThingPlace: Equatable {
    let title: String

    /// After "in": "Movies", "your home folder".
    var inSentence: String {
        self.title == Self.home ? "your home folder" : self.title
    }

    private static let home = "Home folder"

    /// - Parameters:
    ///   - thing: the thing's path.
    ///   - home: the home folder, resolved as `thing` is.
    init(of thing: String, home: String) {
        self.init(thing.split(separator: "/").dropLast(), home: home)
    }

    /// - Parameter folder: the folder itself.
    init(folder: String, home: String) {
        self.init(folder.split(separator: "/")[...], home: home)
    }

    private init(_ folder: ArraySlice<Substring>, home: String) {
        let own = home.split(separator: "/")
        guard !own.isEmpty, folder.starts(with: own) else {
            // With its slash, "/Library" isn't taken for the home folder's own.
            let path = folder.joined(separator: "/")
            self.title = folder.first == "Applications" ? path : "/\(path)"
            return
        }

        let parts = folder.dropFirst(own.count)
        if parts.isEmpty {
            self.title = Self.home
        } else if parts.starts(with: ["Library", "Mobile Documents", "com~apple~CloudDocs"]) {
            self.title = (["iCloud Drive"] + parts.dropFirst(3)).joined(separator: "/")
        } else if parts.starts(with: ["Library", "CloudStorage"]), let account = parts.dropFirst(2).first {
            // "OneDrive-Personal", "GoogleDrive-" and the account.
            self.title = ([account.prefix { $0 != "-" }] + parts.dropFirst(3)).joined(separator: "/")
        } else {
            self.title = parts.joined(separator: "/")
        }
    }
}
