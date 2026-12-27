import Foundation

/// Which build this is, as `Scripts/package_app.sh` writes it into the
/// bundle's Info.plist: the commit, whether the tree had uncommitted changes,
/// and whether the bundle is signed for release. Outside a packaged bundle,
/// as `swift run` starts the app, nothing is known.
public struct BuildIdentity: Equatable, Sendable {
    public var commit: String?
    public var builtWithChanges: Bool
    public var releaseSigned: Bool
    /// Packaged for development rather than for people to download: it runs
    /// beside the released app under its own name, settings and data.
    public var isDevelopment: Bool

    /// Packaged for people to download, which only `package_app.sh` says. Not
    /// the opposite of `isDevelopment`: unpackaged, a build is neither.
    public var isReleased: Bool

    public static let current = BuildIdentity(info: Bundle.main.infoDictionary ?? [:])

    /// The app that carries this command line tool in its Contents/Helpers,
    /// where the tool's own bundle isn't the app's.
    static let aroundTool: BuildIdentity = {
        let tool = Bundle.main.executableURL?.resolvingSymlinksInPath()
        let contents = tool?.deletingLastPathComponent().deletingLastPathComponent()
        return BuildIdentity(contents: contents)
    }()

    /// The app whose Contents folder this is; one that knows nothing when it isn't one.
    init(contents: URL?) {
        let plist = contents.flatMap { try? Data(contentsOf: $0.appending(path: "Info.plist")) }
        let info = plist.flatMap { try? unsafe PropertyListSerialization.propertyList(from: $0, format: nil) }
        self.init(info: info as? [String: Any] ?? [:])
    }

    public init(info: [String: Any]) {
        self.commit = (info["PengkiCommit"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        self.builtWithChanges = info["PengkiTreeDirty"] as? Bool ?? false
        self.releaseSigned = info["PengkiReleaseSigned"] as? Bool ?? false
        self.isDevelopment = info["PengkiDevelopment"] as? Bool ?? false
        self.isReleased = info["PengkiDevelopment"] as? Bool == false
    }

    /// "Pengki", or "Pengki Dev" for a development build, as its bundle
    /// is named, in About and the app menu.
    public var appName: String {
        self.isDevelopment ? "\(ProductInfo.name) Dev" : ProductInfo.name
    }

    /// The folder in `~/Library/Application Support` the app keeps its last
    /// scan in, named like the app, so a development build never reads or
    /// replaces the released app's.
    public var supportFolder: String {
        self.appName
    }

    /// Its name before the rename, DevSweep or DevSweep Dev, which an updated
    /// copy's file still has until the app renames it.
    public var formerAppName: String {
        self.isDevelopment ? "\(ProductInfo.formerName) Dev" : ProductInfo.formerName
    }

    /// The folder it kept its last scan in before the rename, named like the
    /// app was.
    public var formerSupportFolder: String {
        self.formerAppName
    }

    /// "506cc8c", "506cc8c with uncommitted changes", or nil when unknown.
    public var commitDescription: String? {
        self.commit.map { self.builtWithChanges ? "\($0) with uncommitted changes" : $0 }
    }

    /// "Built from 506cc8c.", for the status line of a build not signed for
    /// release, so a development build can be told apart at a glance.
    public var statusNote: String? {
        guard !self.releaseSigned else {
            return nil
        }

        return self.commitDescription.map { "Built from \($0)." }
    }
}
