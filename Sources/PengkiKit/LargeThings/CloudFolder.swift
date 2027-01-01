import Foundation

/// Which cloud keeps a file or folder too, so that removing it here removes
/// it on every other device.
struct CloudFolder {
    /// "iCloud", "Dropbox"; nil when none does.
    let name: String?

    /// - Parameter home: the home folder, resolved.
    init(of path: String, home: String) {
        let provider = "\(home)/Library/CloudStorage/"
        if path.hasBytePrefix(provider) {
            // "OneDrive-Personal", "GoogleDrive-" and the account.
            let folder = path.dropFirst(provider.count).split(separator: "/").first ?? ""
            self.name = folder.split(separator: "-").first.map(String.init)
        } else if path.hasBytePrefix("\(home)/Library/Mobile Documents/")
            || FileManager.default.isUbiquitousItem(at: URL(fileURLWithPath: path))
        {
            self.name = "iCloud"
        } else {
            self.name = nil
        }
    }
}
