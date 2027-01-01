import PengkiKit

/// What uses an entry of the Android screens right now, for the question
/// before it goes.
enum AndroidUse: Equatable {
    case gradle(GradleUse)
    case emulator(EmulatorUse)

    /// A sentence or two each.
    var cautions: [String] {
        switch self {
        case let .gradle(use):
            use.cautions
        case let .emulator(use):
            use.cautions
        }
    }

    /// Whether a question that said this said all that `now` says.
    func covers(_ now: AndroidUse) -> Bool {
        switch (self, now) {
        case let (.gradle(told), .gradle(now)):
            now.running.isSubset(of: told.running)
                && now.unknown.isSubset(of: told.running.union(told.unknown))
        case let (.emulator(told), .emulator(now)):
            // What stays with it is no loss, so it isn't asked again.
            [false, told.isRunning].contains(now.isRunning) || told.isRunning == true
        case (.gradle, .emulator),
             (.emulator, .gradle):
            false
        }
    }
}
