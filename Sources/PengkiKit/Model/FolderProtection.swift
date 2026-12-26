/// Why Pengki never cleans a folder in a custom DerivedData location, even
/// one picked by itself: what docs/safety.md says it never touches.
public enum FolderProtection: String, Sendable, Codable {
    /// In `~/Library`, or in a hidden folder of the home folder, where macOS
    /// and tools keep their own: Archives, UserData, device support,
    /// provisioning profiles, simulators, a coding agent's history.
    case system
    /// It is or holds an Xcode archive.
    case archives
    /// It is an app, or holds an Xcode, an Android Studio, its SDK or an
    /// emulator.
    case tools
    /// A repository above it tracks files in it, or git couldn't say.
    case tracked
}
