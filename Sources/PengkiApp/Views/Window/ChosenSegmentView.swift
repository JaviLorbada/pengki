import SwiftUI

/// The capsule under a picker's chosen segment. In the dark appearance it is
/// tinted glass. In the light one it is a plain fill: over the white track
/// the glass draws white, whatever its tint.
struct ChosenSegmentView: View {
    let glass: Namespace.ID
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        self.capsule
            .overlay {
                if self.contrast == .increased {
                    Capsule().strokeBorder(Palette.chosenSegmentEdge)
                }
            }
    }

    @ViewBuilder
    private var capsule: some View {
        if self.colorScheme == .dark {
            Color.clear
                .glassEffect(.regular.tint(Palette.chosenSegment.opacity(0.8)).interactive(), in: .capsule)
                .glassEffectID("thumb", in: self.glass)
        } else {
            Capsule().fill(Palette.chosenSegment)
        }
    }
}
