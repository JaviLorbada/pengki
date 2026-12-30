/// What may be using Gradle's folders.
public enum GradleUser: Sendable, CaseIterable {
    /// Gradle's background process, of any version. It waits three hours for
    /// the next build before it quits.
    case daemon
    case androidStudio
}

/// Whether what uses Gradle's folders is running.
public protocol GradleUsersReading: Sendable {
    /// Nil when it can't be told.
    func isRunning(_ user: GradleUser) async -> Bool?
}
