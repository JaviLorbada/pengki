/// Why Pengki never cleans a folder in a custom DerivedData location, even
/// one picked by itself: what docs/safety.md says it never touches.
public enum FolderProtection: String, Sendable, Codable {
    /// In `~/Library`, or in a hidden folder of the home folder, where macOS
    /// and tools keep their own: Archives, UserData, device support,
    /// provisioning profiles, simulators, a coding agent's history.
    case system
    /// It is, holds or is inside an Xcode archive.
    case archives
    /// It is or is inside an app, an Android SDK or an emulator, or holds
    /// an Xcode, an Android Studio, an SDK or an emulator.
    case tools
    /// A repository above it tracks files in it, or git couldn't say.
    case tracked
    /// Part of it can't be read, so any of those could be in it.
    case unreadable
}
