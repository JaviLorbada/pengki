import UniformTypeIdentifiers

/// What a big thing is, by its name.
public enum LargeThingKind: Sendable, CaseIterable {
    case app
    /// What an app or a tool keeps, in Library or in a hidden folder of the
    /// home's: one thing, by the app's own folder.
    case appData
    case archive
    case diskImage
    /// A file of no other kind.
    case file
    case folder
    /// A folder macOS shows as one file, or an app's own store, such as a photo
    /// library or Mail's messages: one thing, never opened up.
    case library
    case video
    case virtualMachine

    /// A file's, by its extension.
    init(file name: String) {
        let ending = Self.ending(of: name)
        if Self.machineEndings.contains(ending) || name == "Docker.raw" {
            self = .virtualMachine
        } else if let type = UTType(filenameExtension: ending) {
            self = Self.kinds.first { type.conforms(to: $0.type) }?.kind ?? .file
        } else {
            self = .file
        }
    }

    /// A folder's that macOS shows as one file, by its extension; nil for any other.
    init?(package name: String) {
        let ending = Self.ending(of: name)
        guard !ending.isEmpty, let type = UTType(filenameExtension: ending, conformingTo: .directory) else {
            return nil
        }

        if ending == "app" {
            self = .app
        } else if Self.machineEndings.contains(ending) {
            self = .virtualMachine
        } else if type.conforms(to: .diskImage) {
            self = .diskImage
        } else if type.conforms(to: .package) || Self.libraryEndings.contains(ending) {
            self = .library
        } else {
            return nil
        }
    }

    /// The first that fits: a disk image is an archive to macOS too.
    private static let kinds: [(type: UTType, kind: LargeThingKind)] = [
        (.movie, .video), (.diskImage, .diskImage), (.archive, .archive),
    ]

    /// Virtual machines' disks and bundles, which macOS knows only while
    /// their app is installed.
    private static let machineEndings: Set = ["pvm", "qcow2", "utm", "vdi", "vmdk", "vmwarevm"]

    /// Libraries' too.
    private static let libraryEndings: Set = [
        "aplibrary", "band", "fcpbundle", "imovielibrary", "logicx", "lrlibrary", "musiclibrary", "photoslibrary",
        "tvlibrary", "xcarchive",
    ]

    private static func ending(of name: String) -> String {
        name.lastIndex(of: ".").map { name[name.index(after: $0)...].lowercased() } ?? ""
    }
}
