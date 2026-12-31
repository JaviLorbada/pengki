import SwiftUI

/// The center panel's top: the screen's title and its status as one block
/// and, on the right, what acts on the scan, its progress, Ring or Blocks,
/// and Scan Again or Stop, then the inspector's toggle unless the inspector is
/// docked. The block is centered on the controls' line and ends before them,
/// so no words go under a control. While the sidebar is hidden, the window's
/// controls take the leading end, and the block starts after them, a little
/// higher, with its title on their line.
///
/// Sized from the width it is given, like the footer, so the controls turn
/// into symbols and the status drops sentences instead of asking the column
/// for more room.
struct CenterHeaderView: View {
    @Environment(WindowViewModel.self) private var window
    @Environment(ScanModel.self) private var scan
    @Environment(WorktreesViewModel.self) private var worktrees
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let title: String
    let subtitle: String
    /// Whether the sidebar is hidden, leaving the window's own controls over
    /// the header's leading corner.
    var sidebarHidden = false

    /// The space on each side of the row.
    static let horizontalPadding: CGFloat = 22

    /// Extra room on the leading side of the row for the window's controls,
    /// while the sidebar is hidden and the center panel starts a gap from
    /// the window's edge.
    static let insetWithoutSidebar = WindowLayout.windowControlsEnd - WindowLayout.gap - horizontalPadding

    static let rowHeight = WindowLayout.topRowHeight
    /// Every control in the row is this tall, centered in it.
    static let controlHeight: CGFloat = 28
    /// The least room between the words and the first control.
    static let textGap: CGFloat = 24
    /// How far the words move up while the sidebar is hidden, which puts the
    /// title on the traffic lights' line.
    static let riseWithoutSidebar: CGFloat = 6
    static let height = WindowLayout.headerHeight
    /// Where the floating inspector starts: a gap under the header, as it sits
    /// a gap from the center panel's other edges.
    static let floatingInspectorTop = height + WindowLayout.gap

    /// What the controls show in a width: the header's, less the window's
    /// controls. Each step still leaves the status's first sentence 212
    /// points beside every control, the picker and the inspector's toggle too.
    struct Fit: Equatable {
        /// "Ring" and "Scan Again" rather than their symbols.
        var words: Bool
        /// The bar of how far a scan is.
        var bar: Bool
        /// The widest the menu of worktrees' projects gets, which cuts a long
        /// name; nil for its symbol.
        var projectMenu: CGFloat?

        init(width: CGFloat) {
            self.words = width >= 570
            self.bar = width >= 640
            // The bar takes its room at 640, and past that it can grow.
            self.projectMenu = self.words ? min(180, 120 + max(0, width - 640)) : nil
        }

        /// Whether that menu has the room for the whole name of `project`.
        /// Otherwise the list under the header names it.
        func names(_ project: String) -> Bool {
            self.projectMenu.map { ProjectMenuName(project).width <= $0 } ?? false
        }
    }

    var body: some View {
        let inset = self.sidebarHidden ? Self.insetWithoutSidebar : 0
        GeometryReader { proxy in
            self.row(fit: Fit(width: proxy.size.width - inset), inset: inset)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
        }
        .frame(height: Self.height)
        .animation(self.reduceMotion ? nil : InspectorMotion.animation, value: self.sidebarHidden)
    }

    private func row(fit: Fit, inset: CGFloat) -> some View {
        HStack(spacing: Self.textGap) {
            self.words
                .frame(maxWidth: .infinity, alignment: .leading)
                .offset(y: self.sidebarHidden ? -Self.riseWithoutSidebar : 0)
            self.controls(fit: fit)
                .fixedSize()
        }
        .frame(height: Self.rowHeight)
        .padding(.leading, inset)
        .padding(.top, WindowLayout.controlInset)
        .padding(.horizontal, Self.horizontalPadding)
    }

    /// The title, and under it as many of the status's sentences as fit.
    private var words: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(self.title)
                .font(.title3.weight(.semibold))
                .lineLimit(1)
            ViewThatFits(in: .horizontal) {
                ForEach(StatusSentences(self.subtitle).shorter, id: \.self) { text in
                    Text(text)
                }
            }
            .font(.callout)
            .foregroundStyle(.muted)
            .lineLimit(1)
            .help(self.subtitle)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isStaticText)
            .accessibilityLabel(self.subtitle)
        }
    }

    private func controls(fit: Fit) -> some View {
        @Bindable var window = self.window
        return GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                if self.scan.isScanning, fit.bar {
                    // With the container's default transition, the capsule
                    // appearing when a scan starts stayed invisible and took
                    // no room.
                    ScanCapsuleView()
                        .glassEffectTransition(.identity)
                }
                if window.screen.isOverview {
                    ChartStylePickerView(selection: $window.chartStyle, showsText: fit.words)
                        // Made anew as words turn into symbols, or the glass
                        // under the chosen one keeps its old width.
                        .id(fit.words)
                }
                if window.screen == .worktrees, self.worktrees.projects.canChoose {
                    WorktreeProjectMenuView(fit: fit)
                }
                ScanButtonView(showsText: fit.words)
                if window.inspectorPlacement != .docked {
                    InspectorToggleView()
                }
            }
        }
    }
}

extension EnvironmentValues {
    /// What the window's controls take of the header's width.
    @Entry var headerInset: CGFloat = 0
}

/// Scan Again, or Stop while a scan runs, in words or as a symbol.
struct ScanButtonView: View {
    @Environment(ScanModel.self) private var scan
    let showsText: Bool

    var body: some View {
        let title = self.scan.isScanning ? "Stop" : "Scan Again"
        Button {
            self.scan.isScanning ? self.scan.stopScan() : self.scan.scan()
        } label: {
            if self.showsText {
                Text(title)
            } else {
                HeaderSymbolView(name: self.scan.isScanning ? "stop.fill" : "arrow.clockwise")
            }
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .disabled(!self.scan.canScanOrStop)
        .help(self.scan.isCleaning ? "Scan again once cleaning is done" : self.showsText ? "" : title)
        .accessibilityLabel(title)
    }
}

/// A header control's symbol, in the same box whatever its shape, so every
/// control comes out as tall as the ones with words. VoiceOver reads the
/// control's own label.
struct HeaderSymbolView: View {
    let name: String

    var body: some View {
        Image(systemName: self.name)
            .frame(width: 20, height: 16)
            .accessibilityHidden(true)
    }
}

/// Shows or hides the inspector. It sits in the inspector's top-right corner
/// while the inspector is docked, and in the center panel's header, after
/// Scan Again, while it floats or is hidden. The window has no toolbar strip
/// to put it in.
struct InspectorToggleView: View {
    @Environment(WindowViewModel.self) private var window

    var body: some View {
        let title = AppCommands.inspectorTitle(shown: self.window.inspectorShown)
        Button {
            self.window.toggleInspector()
        } label: {
            HeaderSymbolView(name: "sidebar.trailing")
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .help(title)
        .accessibilityLabel(title)
    }
}

/// A thin bar for how many items are done; its tooltip and VoiceOver say
/// which one is being measured.
struct ScanCapsuleView: View {
    @Environment(ScanModel.self) private var scan

    var body: some View {
        ProgressView(value: self.scan.tally.progress)
            .progressViewStyle(.linear)
            .frame(width: 64)
            .animation(Motion.animation(.easeInOut(duration: 0.25)), value: self.scan.tally.progress)
            .padding(.horizontal, 14)
            .frame(height: CenterHeaderView.controlHeight)
            .glassEffect(.regular, in: .capsule)
            .help(self.capsuleText)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(self.capsuleText)
            .accessibilityValue("\(Int(self.scan.tally.progress * 100)) percent")
    }

    /// "Measuring DerivedData", "Measuring DerivedData and 2 more".
    var capsuleText: String {
        let measuring = self.scan.tally.measuringItems
        guard let first = measuring.last else {
            return "Listing Xcodes and runtimes"
        }

        return measuring.count == 1
            ? "Measuring \(first.shortName)"
            : "Measuring \(first.shortName) and \(measuring.count - 1) more"
    }
}

/// Ring or Blocks as a glass track with a thumb under the chosen one,
/// the way macOS 26 draws a segmented control in a toolbar; outside one, the
/// system control has no glass. Click a segment to choose it, or drag the
/// thumb and let go nearer the other.
struct ChartStylePickerView: View {
    @Binding var selection: WindowViewModel.ChartStyle
    var showsText = true
    @Namespace private var glass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Each segment's frame in the track, where the thumb goes.
    @State private var segmentFrames: [WindowViewModel.ChartStyle: CGRect] = [:]
    /// Where the thumb's center is while it is dragged.
    @State private var dragX: CGFloat?

    private nonisolated static let track = "chart style track"

    var body: some View {
        GlassEffectContainer {
            HStack(spacing: 0) {
                ForEach(WindowViewModel.ChartStyle.allCases) { style in
                    self.segment(style, selected: style == self.selection)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.track)) } action: { frame in
                            self.segmentFrames[style] = frame
                        }
                }
            }
            .coordinateSpace(.named(Self.track))
            .background(alignment: .topLeading) { self.thumb }
            .highPriorityGesture(self.drag)
            .padding(2)
            .frame(height: CenterHeaderView.controlHeight)
            .glassEffect(.regular, in: .capsule)
        }
        .help("Show sizes as a ring or as blocks")
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Chart")
    }

    private func segment(_ style: WindowViewModel.ChartStyle, selected: Bool) -> some View {
        Button {
            withAnimation(self.reduceMotion ? nil : .snappy(duration: 0.25)) { self.selection = style }
        } label: {
            Group {
                if self.showsText {
                    Text(style.rawValue)
                } else {
                    HeaderSymbolView(name: style.systemImage)
                }
            }
            .font(.callout.weight(.medium))
            .foregroundStyle(selected ? AnyShapeStyle(.primary) : AnyShapeStyle(.muted))
            .padding(.horizontal, self.showsText ? 14 : 5)
            .frame(maxHeight: .infinity)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(style.rawValue)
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
    private func nearest(to x: CGFloat) -> WindowViewModel.ChartStyle? {
        self.segmentFrames.min { abs($0.value.midX - x) < abs($1.value.midX - x) }?.key
    }

    /// Moves the thumb with the pointer, then settles it on the nearest segment.
    private var drag: some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .named(Self.track))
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

extension WindowViewModel.ChartStyle {
    var systemImage: String {
        switch self {
        case .ring:
            "chart.pie"
        case .blocks:
            "square.grid.2x2"
        }
    }
}
