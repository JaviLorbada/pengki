import CoreGraphics
import PengkiKit

/// A bar of the Cleaned screen's chart cut into its caches' pieces, with a
/// gap between two.
struct CleanedStack {
    let pieces: [CleanedPiece]

    init(_ caches: [CleanedGroup: CleanedSum], bar: Int, pointsPerKilobyte: CGFloat) {
        let gap: CGFloat = 1.5
        // From the base line. Swift packages' orange and npm's amber are too
        // alike to touch.
        let order: [Family] = [.npm, .xcode, .swiftPackages, .homebrew, .otherTools]
        let parts = (order.map(CleanedGroup.cache) + [.largeThings]).compactMap { group in
            caches[group].flatMap { $0.kilobytes > 0 ? (group: group, size: CGFloat($0.kilobytes)) : nil }
        }
        let total = parts.map(\.size).reduce(0, +)
        // Whatever little was cleaned can be seen, and pointed at.
        let height = max(2, total * pointsPerKilobyte)
        // A piece no taller than its gap is only in the numbers, but for the largest.
        let largest = parts.map(\.size).max()
        let drawn = parts.filter { $0.size == largest || $0.size / total * height >= gap + 1 }
        let room = height - gap * CGFloat(drawn.count - 1)
        let shares = drawn.map(\.size).reduce(0, +)
        var bottom: CGFloat = 0
        self.pieces = drawn.enumerated().map { index, part in
            let top = bottom + part.size / shares * room
            defer { bottom = top + gap }
            return CleanedPiece(
                bar: bar,
                group: part.group,
                bottom: bottom,
                top: top,
                isLast: index == drawn.count - 1,
            )
        }
    }
}
