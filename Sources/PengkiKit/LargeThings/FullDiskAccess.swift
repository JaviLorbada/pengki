import Darwin

/// Whether macOS lets Pengki look everywhere in a home folder. Nothing in
/// macOS says so, so it tries to open a file that only Full Disk Access
/// opens: macOS refuses that without asking anyone. The Mac's own list of
/// permissions is one, on every macOS; the one in the home folder is gone
/// since macOS 27.
struct FullDiskAccess {
    let isGiven: Bool

    /// - Parameter library: the Library every account shares.
    init(library: String) {
        let file = unsafe open("\(library)/Application Support/com.apple.TCC/TCC.db", O_RDONLY)
        self.isGiven = file >= 0
        if file >= 0 {
            close(file)
        }
    }
}
