import PengkiKit

/// What uses an entry of the Android screens right now, for the question
/// before it goes.
enum AndroidUse: Equatable {
    case gradle(GradleUse)

    /// A sentence or two each.
    var cautions: [String] {
        switch self {
        case let .gradle(use):
            use.cautions
        }
    }

    /// Whether a question that said this said all that `now` says.
    func covers(_ now: AndroidUse) -> Bool {
        switch (self, now) {
        case let (.gradle(told), .gradle(now)):
            now.running.isSubset(of: told.running)
                && now.unknown.isSubset(of: told.running.union(told.unknown))
        }
    }
}
