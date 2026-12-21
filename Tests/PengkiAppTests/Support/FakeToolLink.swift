@testable import PengkiApp

/// The command line tool's link as a test sets it, and an error when macOS
/// refuses a change. Keeps what was asked, true to link.
@MainActor
final class FakeToolLink: ToolLinking {
    var status = ToolLinkStatus.notLinked
    var refusal: (any Error)?
    private(set) var asked: [Bool] = []

    func link() throws {
        try self.change(to: .linked)
    }

    func unlink() throws {
        try self.change(to: .notLinked)
    }

    private func change(to status: ToolLinkStatus) throws {
        self.asked.append(status == .linked)
        if let refusal = self.refusal {
            throw refusal
        }
        self.status = status
    }
}
