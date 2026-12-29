public import Foundation

/// How long nothing may have changed in a worktree's build folder before
/// Pengki counts it and cleans it with the others: until then, a build may be
/// running in it. Everything that says how long takes it from here.
public struct QuietTime: Sendable {
    private let hours = 2

    public init() {}

    /// "2 hours".
    public var text: String {
        "\(self.hours) hours"
    }

    /// When it began, for one that ends at `now`.
    public func start(before now: Date) -> Date {
        now.addingTimeInterval(TimeInterval(-self.hours * 3600))
    }
}
