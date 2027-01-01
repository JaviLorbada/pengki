/// What the question before an emulator goes has to say about it.
public struct EmulatorUse: Sendable, Equatable {
    /// Nil when Pengki couldn't tell.
    public let isRunning: Bool?
    /// The file with its name that starts another emulator, and stays.
    public let otherStart: OtherEmulatorStart?
    /// The file with its name when nobody can tell what it starts: it is a
    /// link, or it or a folder it names can't be read. It goes too.
    public let unclearFile: String?
    /// The folder they are in when it can't be listed: a file by another name
    /// that starts the emulator would stay.
    public let closedFolder: String?

    public init(
        isRunning: Bool? = false,
        otherStart: OtherEmulatorStart? = nil,
        unclearFile: String? = nil,
        closedFolder: String? = nil,
    ) {
        self.isRunning = isRunning
        self.otherStart = otherStart
        self.unclearFile = unclearFile
        self.closedFolder = closedFolder
    }
}
