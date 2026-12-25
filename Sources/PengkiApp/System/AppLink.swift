import Foundation

/// A link in the home folder to a part of this copy of the app, so the part
/// updates with it: `~/.local/bin/pengki` for the command line tool, or the
/// skill in a coding agent's skills folder. No admin password: the folders
/// are the person's.
///
/// Only a link to this very copy's part is its own, so Pengki and Pengki Dev
/// never take each other's, and anything else under that name stays. One
/// exception: a broken link to an app of this name, which this app left
/// behind when it moved, can be replaced.
@MainActor
struct AppLink: AppLinking {
    private let part: LinkedPart
    private let path: String
    private let bundle: URL

    init(_ part: LinkedPart, home: String, bundle: URL = Bundle.main.bundleURL) {
        self.part = part
        self.path = "\(home)/\(part.pathInHome)"
        self.bundle = bundle
    }

    var status: LinkStatus {
        guard FileManager.default.fileExists(atPath: self.target) else {
            return .notInApp
        }
        guard !self.bundle.isTranslocated else {
            return .appNotInPlace
        }
        guard let destination = self.destination else {
            // `attributesOfItem` doesn't follow links, so this is a file.
            let isTaken = (try? FileManager.default.attributesOfItem(atPath: self.path)) != nil
            return isTaken ? .taken(destination: nil) : .notLinked
        }

        if destination == self.target {
            return .linked
        }
        return self.isLeftBehind(destination) ? .leftBehind : .taken(destination: destination)
    }

    func link() throws {
        guard self.status.canInstall else {
            return
        }

        if self.destination != nil {
            try FileManager.default.removeItem(atPath: self.path)
        }
        let folder = URL(fileURLWithPath: self.path).deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // Fails, replacing nothing, if something took the name meanwhile.
        try FileManager.default.createSymbolicLink(atPath: self.path, withDestinationPath: self.target)
    }

    func unlink() throws {
        guard self.status == .linked else {
            return
        }

        try FileManager.default.removeItem(atPath: self.path)
    }

    private var target: String {
        self.bundle.appending(path: self.part.pathInApp).path(percentEncoded: false)
    }

    /// Where the link points; nil when there is none.
    private var destination: String? {
        try? FileManager.default.destinationOfSymbolicLink(atPath: self.path)
    }

    private func isLeftBehind(_ destination: String) -> Bool {
        destination.hasSuffix("/\(self.bundle.lastPathComponent)/\(self.part.pathInApp)")
            && !FileManager.default.fileExists(atPath: destination)
    }
}
