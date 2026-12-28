#if DEBUG
import PengkiKit

extension Screen {
    /// The cache a debug launch or a snapshot names, as `cache:npm` does.
    init?(cacheNamed name: String) {
        let prefix = "cache:"
        guard name.hasPrefix(prefix), let family = Family(rawValue: String(name.dropFirst(prefix.count))) else {
            return nil
        }

        self = .cache(family)
    }
}
#endif
