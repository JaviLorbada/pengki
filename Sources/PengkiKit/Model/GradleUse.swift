/// What uses Gradle's folders right now, for the question before one goes.
public struct GradleUse: Sendable, Equatable {
    public let running: Set<GradleUser>
    /// Those Pengki couldn't tell about.
    public let unknown: Set<GradleUser>

    public init(running: Set<GradleUser> = [], unknown: Set<GradleUser> = []) {
        self.running = running
        self.unknown = unknown
    }
}
