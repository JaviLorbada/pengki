import AppKit

/// The app a folder in Library belongs to: by the bundle id most are named
/// after, "com.apple.podcasts", or by its name, "Slack".
struct WorkspaceAppFinder: AppFinding {
    /// Where to look for an app by its name.
    let applications: [String]

    @concurrent
    func app(keeping path: String) async -> KeepingApp? {
        let folder = URL(fileURLWithPath: path).lastPathComponent
        let named = self.applications
            .map { "\($0)/\(folder).app" }
            .first { FileManager.default.fileExists(atPath: $0) }
        guard let app = named ?? self.path(ofBundleID: folder) else {
            return nil
        }

        let name = FileManager.default.displayName(atPath: app)
        return KeepingApp(name: name.hasSuffix(".app") ? String(name.dropLast(4)) : name, path: app)
    }

    /// A group's folder has the developer's team or "group" before the id.
    private func path(ofBundleID folder: String) -> String? {
        let parts = folder.split(separator: ".")
        let isTeam = parts.first.map { $0.count == 10 && $0.allSatisfy { $0.isUppercase || $0.isNumber } } ?? false
        let candidates = isTeam || parts.first == "group"
            ? [folder, parts.dropFirst().joined(separator: ".")]
            : [folder]
        return candidates.lazy
            .filter { $0.contains(".") }
            .compactMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0)?.path }
            .first
    }
}

extension WorkspaceAppFinder {
    /// Looks where apps are for the account whose home folder is `home`.
    init(home: String) {
        self.init(applications: ["/Applications", "/System/Applications", "\(home)/Applications"])
    }
}
