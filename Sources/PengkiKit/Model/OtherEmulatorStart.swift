/// An `.ini` file beside an emulator that has its name and leads to another
/// folder, as when it was moved to another disk.
public struct OtherEmulatorStart: Sendable, Equatable {
    /// `Pixel_8.ini`.
    public let file: String
    /// The folder it leads to, as the file has it; nil when it names none.
    public let folder: String?
    /// Whether that folder is there now.
    public let isThere: Bool

    public init(file: String, folder: String?, isThere: Bool) {
        self.file = file
        self.folder = folder
        self.isThere = isThere
    }
}
