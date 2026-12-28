import Foundation
import PengkiKit

/// Something got a link's place as it was removed, and couldn't go back
/// because its name was taken again. Nothing is lost: this says where it is.
struct SetAsideError: LocalizedError, Equatable {
    /// Where it is now.
    let path: String

    /// Sentences of their own, which Settings shows as they are.
    var errorDescription: String? {
        "Something else took the link's place while \(ProductInfo.name) was changing it, and couldn't be put back. "
            + "\(ProductInfo.name) didn't delete it: it's now at \(self.path). Move it back if you need it."
    }
}
