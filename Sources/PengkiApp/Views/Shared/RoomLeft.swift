import SwiftUI

/// What it holds takes the room the rest of its row leaves and asks for none,
/// so it never decides whether the row fits on one line.
struct RoomLeft: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        guard let detail = subviews.first else {
            return .zero
        }

        let size = detail.sizeThatFits(proposal)
        return CGSize(width: proposal.width == nil ? 0 : size.width, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }

    /// The detail's own, so it stays on the line of what is beside it. None
    /// where the detail sets none, so the name's first line leads the row.
    func explicitAlignment(
        of guide: VerticalAlignment,
        in bounds: CGRect,
        proposal _: ProposedViewSize,
        subviews: Subviews,
        cache _: inout (),
    ) -> CGFloat? {
        subviews.first.flatMap { $0.dimensions(in: ProposedViewSize(bounds.size))[explicit: guide] }
    }
}
