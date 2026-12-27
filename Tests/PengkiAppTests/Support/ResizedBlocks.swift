import SwiftUI

/// The room the blocks have in the window, which a test changes.
@MainActor
@Observable
final class ResizedBlocks {
    private(set) var size = CGSize(width: 260, height: 90)

    func resize(to size: CGSize) {
        self.size = size
    }

    func showing(_ blocks: some View) -> some View {
        GeometryReader { _ in
            blocks.frame(width: self.size.width, height: self.size.height)
        }
    }
}
