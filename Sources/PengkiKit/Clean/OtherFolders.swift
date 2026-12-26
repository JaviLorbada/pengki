/// DerivedData's other folders as a clean of them starts, with which folder
/// each one is: what takes the name of one before its turn stays.
struct OtherFolders {
    private let ids: [String: FileID?]

    init(_ paths: Set<String> = []) {
        self.ids = Dictionary(uniqueKeysWithValues: paths.map { ($0, FileID($0)) })
    }

    /// Why the folder now at `path` stays, as a warning; nil when it can go,
    /// or isn't one of these.
    func reasonToKeep(_ path: String, files: any FileSystemAccess, policy: PathPolicy) -> String? {
        guard let id = self.ids[path] else {
            return nil
        }
        guard DerivedDataScanner.project(at: path, kilobytes: 0, files: files) == nil else {
            return "Skipped \(policy.tilde(path)): it's a project's build folder now."
        }

        return FileID(path) == id ? nil : "Skipped \(policy.tilde(path)): it changed during the clean."
    }
}
