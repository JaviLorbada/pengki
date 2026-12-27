/// DerivedData's other folders as a clean of them starts, with which folder
/// each one is: what takes the name of one before its turn stays. Or the one
/// folder a question told of, as it was then.
struct OtherFolders {
    private let ids: [String: FileID?]
    /// Whether it is the one a question told of. Xcode didn't make that one,
    /// though it can hold an `info.plist` as a project's build folder does.
    private let isAskedAbout: Bool

    init(_ paths: Set<String> = []) {
        self.ids = Dictionary(uniqueKeysWithValues: paths.map { ($0, FileID($0)) })
        self.isAskedAbout = false
    }

    init(_ folder: UnrecognizedFolder, told: FolderCheck) {
        self.ids = [folder.path: told.id]
        self.isAskedAbout = true
    }

    /// Why the folder at `path`, which was `noted` before the clean's checks,
    /// stays, as a warning; nil when it can go, or isn't one of these. Looks
    /// at the path again, as deleting for good never compares what went.
    func reasonToKeep(_ path: String, id noted: FileID, files: any FileSystemAccess, policy: PathPolicy) -> String? {
        guard let id = self.ids[path] else {
            return nil
        }
        guard !self.isAskedAbout else {
            return noted == id && FileID(path) == id
                ? nil
                : "Skipped \(policy.tilde(path)): another folder took its place since Pengki asked."
        }
        guard DerivedDataScanner.project(at: path, kilobytes: 0, files: files) == nil else {
            return "Skipped \(policy.tilde(path)): it's a project's build folder now."
        }

        return noted == id && FileID(path) == id ? nil : "Skipped \(policy.tilde(path)): it changed during the clean."
    }
}
