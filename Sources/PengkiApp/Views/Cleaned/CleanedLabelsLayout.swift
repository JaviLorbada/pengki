import SwiftUI

/// The labels under the chart's bars, each at its bar and moved in where it
/// would pass the lines' ends. Swift Charts leaves out a label that does.
struct CleanedLabelsLayout: Layout {
    /// Where each label goes, from the leading edge.
    let anchors: [CGFloat]
    /// Whether a label's middle goes there, or its leading edge.
    let isCentered: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        CGSize(
            width: proposal.width ?? 0,
            height: subviews.map { $0.sizeThatFits(.unspecified).height }.max() ?? 0,
        )
    }

    func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        for (subview, anchor) in zip(subviews, self.anchors) {
            let width = subview.sizeThatFits(.unspecified).width
            let leading = min(max(anchor - (self.isCentered ? width / 2 : 0), 0), bounds.width - width)
            subview.place(at: CGPoint(x: bounds.minX + leading, y: bounds.minY), proposal: .unspecified)
        }
    }
}
