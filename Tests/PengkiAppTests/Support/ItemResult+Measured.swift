import Foundation
import PengkiKit

extension ItemResult {
    /// A measured result for `item`, in one folder.
    init(_ item: Item, kilobytes: Int64, lastModified: Date? = nil) {
        self.init(
            item: item,
            paths: ["/Users/someone/\(item.rawValue)"],
            kilobytes: kilobytes,
            location: "",
            lastModified: lastModified,
        )
    }
}
