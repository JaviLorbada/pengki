import PengkiKit

extension FolderProtection {
    /// What a folder's line says in place of a tick.
    var reason: String {
        switch self {
        case .system:
            "In your Library or a hidden folder, so Pengki never cleans it"
        case .archives:
            "Holds Xcode Archives, so Pengki never cleans it"
        case .tools:
            "An app, or holds Xcode or Android tools, so Pengki never cleans it"
        case .tracked:
            "Part of a git repository, so Pengki never cleans it"
        case .unreadable:
            "Not all of it can be read, so Pengki never cleans it"
        }
    }
}
