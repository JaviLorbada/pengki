import Foundation

/// A program macOS runs on its own, which nobody can quit from the Dock: a
/// helper, an extension, or an app without a window, such as Siri, which keeps
/// the photo library open all day.
struct BackgroundProgram {
    /// Where macOS's own apps are, some of them among its services.
    private let applications: [String]
    /// Always open, and nobody can quit it, though it doesn't say so.
    private let finder = "/System/Library/CoreServices/Finder.app"
    /// Where macOS keeps what it updates apart from the rest, such as Safari and
    /// WebKit. Each holds an `App` and an `OS`, with the same folders as `/`.
    private let cryptexes = [
        "/System/Cryptexes/",
        "/System/Volumes/Preboot/Cryptexes/Incoming/",
        "/System/Volumes/Preboot/Cryptexes/",
    ]

    init(applications: [String] = ["/System/Applications", "/System/Library/CoreServices"]) {
        self.applications = applications
    }

    /// Whether the program at `path` is one. An app of macOS's own says it in
    /// its Info.plist. One that doesn't say is named: a name too many only adds
    /// a sentence, and one too few can cost someone their changes.
    func matches(_ path: String) -> Bool {
        let place = self.besidesCryptex(path)
        guard self.applications.contains(where: { place.hasBytePrefix("\($0)/") }) else {
            return ["/System/Library/", "/usr/libexec/", "/usr/sbin/"].contains { place.hasBytePrefix($0) }
        }
        guard !place.hasBytePrefix("\(self.finder)/"), !path.contains(".appex/"),
              let end = path.range(of: ".app/", options: .backwards)
        else {
            return true
        }

        let app = Bundle(path: String(path[..<end.lowerBound]) + ".app")
        return ["LSUIElement", "LSBackgroundOnly"].contains { self.isYes(app?.object(forInfoDictionaryKey: $0)) }
    }

    /// Some of macOS's apps write it as text, such as "1" or "YES".
    private func isYes(_ flag: Any?) -> Bool {
        flag as? Bool ?? ["1", "yes", "true"].contains((flag as? String)?.lowercased())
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
