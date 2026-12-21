import SwiftUI

extension View {
    /// Puts a number in its new place as soon as it changes. Against a
    /// trailing edge, one that gets shorter would otherwise appear where the
    /// longer one began, and slide back to the edge.
    func inPlaceAtOnce(as value: some Equatable) -> some View {
        self.animation(nil, value: value)
    }
}
