@testable import PengkiApp

/// A link to a part of the app as a test sets it, and an error when macOS
/// refuses a change. Keeps what was asked, true to link.
@MainActor
final class FakeAppLink: AppLinking {
    var status = LinkStatus.notLinked
    var refusal: (any Error)?
    private(set) var asked: [Bool] = []

    func link() throws {
        try self.change(to: .linked)
    }

    func unlink() throws {
        try self.change(to: .notLinked)
    }

    private func change(to status: LinkStatus) throws {
        self.asked.append(status == .linked)
        if let refusal = self.refusal {
            throw refusal
        }
        self.status = status
    }
}
