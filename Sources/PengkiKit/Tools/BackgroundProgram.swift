import Foundation

/// A program macOS runs on its own, which nobody can quit from the Dock: a
/// helper, an extension, or an app without a window, such as Siri, which keeps
/// the photo library open all day.
struct BackgroundProgram {
    /// Where macOS's own apps are.
    private let applications: String

    init(applications: String = "/System/Applications") {
        self.applications = applications
    }

    /// Whether the program at `path` is one.
    func matches(_ path: String) -> Bool {
        if ["/System/Library/", "/usr/libexec/", "/usr/sbin/"].contains(where: { path.hasBytePrefix($0) }) {
            return true
        }
        guard path.hasBytePrefix("\(self.applications)/"), let end = path.range(of: ".app/") else {
            return false
        }

        let app = Bundle(path: String(path[..<end.lowerBound]) + ".app")
        return path.contains(".appex/") || app?.object(forInfoDictionaryKey: "LSUIElement") as? Bool == true
    }
}
