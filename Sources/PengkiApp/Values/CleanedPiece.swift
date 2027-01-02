import CoreGraphics // swiftlint:disable:this unused_import - the file's only source of CGFloat
import PengkiKit

/// One cache's part of a bar in the Cleaned screen's chart, in points up from
/// the base line.
struct CleanedPiece: Hashable, Identifiable {
    /// Its bar, counted from the oldest.
    let bar: Int
    let group: CleanedGroup
    let bottom: CGFloat
    let top: CGFloat
    /// Whether it ends the bar, and has its round corners.
    let isLast: Bool

    var id: Self {
        self
    }
}
