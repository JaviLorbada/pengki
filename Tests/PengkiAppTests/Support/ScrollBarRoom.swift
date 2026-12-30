import CoreGraphics // swiftlint:disable:this unused_import - the file's only source of CGFloat
import Observation

/// The room a scroll bar that always shows takes beside what scrolls.
@MainActor
@Observable
final class ScrollBarRoom {
    private(set) var width: CGFloat = 0

    /// As once a mouse is connected.
    func take() {
        self.width = 15
    }
}
