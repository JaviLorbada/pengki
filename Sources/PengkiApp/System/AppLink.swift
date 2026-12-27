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
    private let place: SymbolicLink
    private let bundle: URL

    init(_ part: LinkedPart, home: String, bundle: URL = Bundle.main.bundleURL) {
        self.part = part
        self.place = SymbolicLink(path: "\(home)/\(part.pathInHome)")
        self.bundle = bundle
    }

    var status: LinkStatus {
        guard FileManager.default.fileExists(atPath: self.bundle.path(percentEncoded: false)) else {
            return .appMoved
        }
        guard self.isInApp else {
            return .notInApp
        }
        guard !self.bundle.isTranslocated else {
            return .appNotInPlace
        }
        guard !self.place.isUnreadable else {
            return .unreadable
        }
        guard let destination = self.place.destination else {
            // `attributesOfItem` doesn't follow links, so this is a file.
            let isTaken = (try? FileManager.default.attributesOfItem(atPath: self.place.path)) != nil
            return isTaken ? .taken(destination: nil) : .notLinked
        }

        if destination == self.target {
            return .linked
        }
        guard self.place.isBroken else {
            return .taken(destination: destination)
        }

        return self.isThisApps(destination) ? .leftBehind : .broken(destination: destination)
    }

    func link() throws {
        guard self.status.canInstall else {
            return
        }

        // Read before the status, so only the link the status is about can go.
        if let destination = self.place.destination, self.isThisApps(destination), self.status == .leftBehind {
            try self.place.remove(leadingTo: destination)
        }
        let folder = URL(fileURLWithPath: self.place.path).deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // Fails, replacing nothing, if something took the name meanwhile.
        try FileManager.default.createSymbolicLink(atPath: self.place.path, withDestinationPath: self.target)
    }

    func unlink() throws {
        guard self.status == .linked else {
            return
        }

        try self.place.remove(leadingTo: self.target)
    }

    /// Whether this copy carries the part, and the tool as one that can run.
    private var isInApp: Bool {
        self.part == .tool
            ? FileManager.default.isExecutableFile(atPath: self.target)
            : FileManager.default.fileExists(atPath: self.target)
    }

    /// Whether `destination` is where an app of this name would have the
    /// part: another name may be Pengki Dev's.
    private func isThisApps(_ destination: String) -> Bool {
        destination.hasSuffix("/\(self.bundle.lastPathComponent)/\(self.part.pathInApp)")
    }

    private var target: String {
        self.bundle.appending(path: self.part.pathInApp).path(percentEncoded: false)
    }
}
