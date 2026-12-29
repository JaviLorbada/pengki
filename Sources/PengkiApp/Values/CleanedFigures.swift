import PengkiKit

/// What the Cleaned screen says around its chart: of the whole period, or of
/// the bar pointed at.
struct CleanedFigures: Equatable {
    /// "147.3 GB", no surer than the record is.
    let number: String
    /// Whether the number is a word for nothing, drawn quieter.
    let isNothing: Bool
    /// "1 October to today, week by week", or why there is no number.
    let dates: String
    /// Why the number isn't surer, and what it leaves out.
    let notes: [String]
    /// The caches cleaned in the whole period, so they keep their places.
    let caches: [CleanedCache]

    /// "14.8 GB, Xcode 11.6 GB, npm 1.1 GB", as VoiceOver reads a bar after
    /// its dates.
    var spoken: String {
        ([self.number] + self.caches.compactMap { cache in
            cache.size.map { "\(cache.family.name) \($0)" }
        }).joined(separator: ", ")
    }
}
