import Foundation
import PengkiKit

/// What was moved aside to remove a link couldn't be put back, whatever the
/// reason. Nothing is lost: this says where it is.
struct SetAsideError: LocalizedError, Equatable {
    /// Where it is now.
    let path: String

    /// Sentences of their own, which Settings shows as they are.
    var errorDescription: String? {
        "\(ProductInfo.name) moved what was in the link's place aside, and couldn't put it back. Nothing was deleted: "
            + "it's now at \(self.path). Move it back if you need it."
    }
}
