import Foundation

extension URL {
    /// Whether this is the read-only copy macOS runs a downloaded app from
    /// until it's moved (App Translocation). Its path changes at each launch.
    var isTranslocated: Bool {
        self.path(percentEncoded: false).contains("/AppTranslocation/")
    }
}
