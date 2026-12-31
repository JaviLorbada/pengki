import PengkiKit

extension LargeThingKind {
    /// What the list and the inspector call one, where another thing has its screen.
    var title: String {
        switch self {
        case .app:
            "App"
        case .appData:
            "App data"
        case .archive:
            "Archive"
        case .diskImage:
            "Disk image"
        case .file:
            "File"
        case .folder:
            "Folder"
        case .library:
            "Library"
        case .video:
            "Video"
        case .virtualMachine:
            "Virtual machine"
        }
    }
}
