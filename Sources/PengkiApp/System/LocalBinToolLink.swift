import Foundation
import PengkiKit

/// `~/.local/bin/pengki`, a link to the tool inside this copy of the app, so
/// the tool updates with it. No admin password: the folder is the person's.
///
/// Only a link to this very copy's tool is its own, so Pengki and Pengki Dev
/// never take each other's, and anything else called `pengki` stays. One
/// exception: a broken link to an app of this name, which this app left
/// behind when it moved, can be replaced.
@MainActor
struct LocalBinToolLink: ToolLinking {
    private let folder: String
    private let path: String
    private let bundle: URL
    /// Where the tool is inside an app: its name differs from the app's
    /// executable only by case, so the two can't share `Contents/MacOS`.
    private let toolInBundle = "Contents/Helpers/\(ProductInfo.cliName)"

    init(home: String, bundle: URL = Bundle.main.bundleURL) {
        self.folder = "\(home)/.local/bin"
        self.path = "\(home)/.local/bin/\(ProductInfo.cliName)"
        self.bundle = bundle
    }

    var status: ToolLinkStatus {
        guard FileManager.default.isExecutableFile(atPath: self.tool) else {
            return .noTool
        }
        guard !self.bundle.isTranslocated else {
            return .appNotInPlace
        }
        guard let destination = self.destination else {
            // `attributesOfItem` doesn't follow links, so this is a file.
            let isTaken = (try? FileManager.default.attributesOfItem(atPath: self.path)) != nil
            return isTaken ? .taken(destination: nil) : .notLinked
        }

        if destination == self.tool {
            return .linked
        }
        return self.isLeftBehind(destination) ? .notLinked : .taken(destination: destination)
    }

    func link() throws {
        guard self.status == .notLinked else {
            return
        }

        if self.destination != nil {
            try FileManager.default.removeItem(atPath: self.path)
        }
        try FileManager.default.createDirectory(atPath: self.folder, withIntermediateDirectories: true)
        // Fails, replacing nothing, if something took the name meanwhile.
        try FileManager.default.createSymbolicLink(atPath: self.path, withDestinationPath: self.tool)
    }

    func unlink() throws {
        guard self.status == .linked else {
            return
        }

        try FileManager.default.removeItem(atPath: self.path)
    }

    private var tool: String {
        self.bundle.appending(path: self.toolInBundle).path(percentEncoded: false)
    }

    /// Where the link points; nil when there is none.
    private var destination: String? {
        try? FileManager.default.destinationOfSymbolicLink(atPath: self.path)
    }

    private func isLeftBehind(_ destination: String) -> Bool {
        destination.hasSuffix("/\(self.bundle.lastPathComponent)/\(self.toolInBundle)")
            && !FileManager.default.fileExists(atPath: destination)
    }
}
