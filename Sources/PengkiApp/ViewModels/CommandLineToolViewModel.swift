import Foundation
import Observation

/// Settings' Command Line tab: whether the tool inside the app is linked
/// into the person's `~/.local/bin`, linking it, and taking the link away.
/// The person can change the link in Terminal as well, so Settings reads it
/// again whenever it shows.
@MainActor
@Observable
final class CommandLineToolViewModel {
    private(set) var status = ToolLinkStatus.noTool
    /// Why macOS refused the last change, until the next one.
    private(set) var error: String?
    @ObservationIgnored private let toolLink: any ToolLinking

    init(toolLink: any ToolLinking) {
        self.toolLink = toolLink
    }

    func refresh() {
        self.status = self.toolLink.status
    }

    func install() {
        self.change { try self.toolLink.link() }
    }

    func remove() {
        self.change { try self.toolLink.unlink() }
    }

    private func change(_ change: () throws -> Void) {
        self.error = nil
        do {
            try change()
        } catch {
            self.error = "The command line tool didn't change: \(error.localizedDescription)"
        }
        self.refresh()
    }
}
