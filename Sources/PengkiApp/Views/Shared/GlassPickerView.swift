import SwiftUI

/// A few choices in the header, as a glass track with a thumb under the
/// chosen one, the way macOS 26 draws a segmented control in a toolbar; outside
/// one, the system control has no glass. Click a segment to choose it, or drag
/// the thumb and let go nearer another.
struct GlassPickerView<Choice: Hashable & Identifiable, Segment: View>: View {
    @Namespace private var glass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Each segment's frame in the track, where the thumb goes.
    @State private var segmentFrames: [Choice: CGRect] = [:]
    /// Where the thumb's center is while it is dragged.
    @State private var dragX: CGFloat?
    /// What VoiceOver calls it.
    let label: String
    let help: String
    let choices: [Choice]
    /// What VoiceOver calls each.
    let name: (Choice) -> String
    @Binding var selection: Choice
    @ViewBuilder let segment: (Choice) -> Segment

    private let track = "glass picker track"

    var body: some View {
        GlassEffectContainer {
            HStack(spacing: 0) {
                ForEach(self.choices) { choice in
                    self.button(choice, selected: choice == self.selection)
                        .onGeometryChange(for: CGRect.self) { [track] in $0.frame(in: .named(track)) } action: {
                            self.segmentFrames[choice] = $0
                        }
                }
            }
            .coordinateSpace(.named(self.track))
            .background(alignment: .topLeading) { self.thumb }
            .highPriorityGesture(self.drag)
            .padding(2)
            .frame(height: CenterHeaderView.controlHeight)
            .glassEffect(.regular, in: .capsule)
        }
        .help(self.help)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(self.label)
    }

    private func button(_ choice: Choice, selected: Bool) -> some View {
        Button {
            withAnimation(self.reduceMotion ? nil : .snappy(duration: 0.25)) { self.selection = choice }
        } label: {
            self.segment(choice)
                .font(.callout.weight(.medium))
                .foregroundStyle(selected ? AnyShapeStyle(.primary) : AnyShapeStyle(.muted))
                .frame(maxHeight: .infinity)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(self.name(choice))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// Under the chosen segment, or under the pointer while dragged.
    @ViewBuilder
    private var thumb: some View {
        if let frame = self.thumbFrame {
            ChosenSegmentView(glass: self.glass)
                .frame(width: frame.width, height: frame.height)
                .offset(x: frame.minX, y: frame.minY)
                .accessibilityHidden(true)
        }
    }

    private var thumbFrame: CGRect? {
        guard var frame = self.segmentFrames[self.selection] else {
            return nil
        }

        if let dragX, let nearest = self.nearest(to: dragX), let width = self.segmentFrames[nearest]?.width {
            let frames = self.segmentFrames.values
            let leading = frames.map(\.minX).min() ?? 0
            let trailing = frames.map(\.maxX).max() ?? 0
            frame.size.width = width
            frame.origin.x = min(max(dragX - width / 2, leading), trailing - width)
        }
        return frame
    }

    /// The segment whose middle is closest to `x`.
    private func nearest(to x: CGFloat) -> Choice? {
        self.segmentFrames.min { abs($0.value.midX - x) < abs($1.value.midX - x) }?.key
    }

    /// Moves the thumb with the pointer, then settles it on the nearest segment.
    private var drag: some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .named(self.track))
            .onChanged { value in self.dragX = value.location.x }
            .onEnded { value in
                let chosen = self.nearest(to: value.location.x) ?? self.selection
                withAnimation(self.reduceMotion ? nil : .snappy(duration: 0.25)) {
                    self.selection = chosen
                    self.dragX = nil
                }
            }
    }
}
