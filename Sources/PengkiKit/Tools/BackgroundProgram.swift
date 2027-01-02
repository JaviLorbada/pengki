import Foundation

/// A program macOS runs on its own, which nobody can quit from the Dock: a
/// helper, an extension, or an app without a window, such as Siri, which keeps
/// the photo library open all day.
struct BackgroundProgram {
    /// Where macOS's own apps are.
    private let applications: [String]
    /// Where macOS keeps what it updates apart from the rest, such as Safari and
    /// WebKit. Each holds an `App` and an `OS`, with the same folders as `/`.
    private let cryptexes = [
        "/System/Cryptexes/",
        "/System/Volumes/Preboot/Cryptexes/Incoming/",
        "/System/Volumes/Preboot/Cryptexes/",
    ]

    init(applications: [String] = ["/System/Applications", "/System/Library/CoreServices/Applications"]) {
        self.applications = applications
    }

    /// Whether the program at `path` is one.
    func matches(_ path: String) -> Bool {
        let place = self.besidesCryptex(path)
        guard self.applications.contains(where: { place.hasBytePrefix("\($0)/") }) else {
            return ["/System/Library/", "/usr/libexec/", "/usr/sbin/"].contains { place.hasBytePrefix($0) }
        }
        guard let end = path.range(of: ".app/") else {
            return false
        }

        let app = Bundle(path: String(path[..<end.lowerBound]) + ".app")
        return path.contains(".appex/") || app?.object(forInfoDictionaryKey: "LSUIElement") as? Bool == true
    }

    /// `path` without the Cryptex it is in: "/usr/libexec/…" for
    /// "/System/Cryptexes/App/usr/libexec/…".
    private func besidesCryptex(_ path: String) -> String {
        guard let root = self.cryptexes.first(where: { path.hasBytePrefix($0) }) else {
            return path
        }

        return "/" + path.removingPrefix(root).split(separator: "/").dropFirst().joined(separator: "/")
    }
}
