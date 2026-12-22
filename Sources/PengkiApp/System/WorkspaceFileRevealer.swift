import AppKit

/// Finder, through the workspace: one window on the path's folder, with
/// the path selected. Nothing opens for a path that is gone.
@MainActor
struct WorkspaceFileRevealer: FileRevealing {
    func reveal(_ path: String) {
        guard FileManager.default.fileExists(atPath: path) else {
            return
        }

        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }
}
