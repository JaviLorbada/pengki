import PengkiKit
import SwiftUI

struct OverviewView: View {
    @Environment(WindowViewModel.self) private var window
    @Environment(OverviewViewModel.self) private var overview

    var body: some View {
        // The footer is a bar the items scroll under, softened by the scroll
        // edge effect, like the header above.
        ScrollView {
            OverviewContentView()
        }
        .scrollEdgeEffectStyle(.soft, for: .bottom)
        .safeAreaBar(edge: .bottom) {
            OverviewFooterView()
                .padding(.horizontal, 22)
                .padding(.top, 12)
                .padding(.bottom, WindowLayout.controlInset)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                    self.window.overviewFooterMeasured(height)
                }
        }
        .animation(Motion.animation(.easeInOut(duration: 0.4)), value: self.window.chartStyle)
        .onChange(of: self.overview.family, initial: true) {
            self.overview.keepSelection()
        }
    }
}

/// The chart card, the items and any notes from the scan.
struct OverviewContentView: View {
    @Environment(WindowViewModel.self) private var window
    @Environment(OverviewViewModel.self) private var overview
    @Environment(ScanModel.self) private var scan
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @AccessibilityFocusState private var spoken: Item?

    var body: some View {
        ScrollViewReader { scroll in
            self.content(scroll)
        }
    }

    private func content(_ scroll: ScrollViewProxy) -> some View {
        let contrast = ChartContrast(self.colorSchemeContrast)
        return VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Group {
                    switch self.window.chartStyle {
                    case .ring:
                        RingChartView(contrast: contrast)
                    case .blocks:
                        BlocksChartView(contrast: contrast)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity, minHeight: 280, maxHeight: 280)
                .card()

                // On one line, or on two where the panel is narrow.
                ViewThatFits(in: .horizontal) {
                    HStack {
                        self.chartNote
                        Spacer()
                        self.earlierCleansButton(scroll)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        self.chartNote
                        self.earlierCleansButton(scroll)
                    }
                }
                .font(.caption)
                .padding(.horizontal, 4)
            }

            VStack(alignment: .leading, spacing: 6) {
                ItemsCardView(contrast: contrast, spoken: self.$spoken)
                if let note = self.overview.leftOutNote {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)
                }
            }

            if !self.scan.warnings.isEmpty {
                WarningsNoteView(warnings: self.scan.warnings)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 18)
    }

    private var chartNote: some View {
        Text("Small items are drawn larger so they stay visible.")
            .foregroundStyle(.muted)
    }

    /// What can be put back from before the last scan, just above the list,
    /// where its row may be far down.
    @ViewBuilder
    private func earlierCleansButton(_ scroll: ScrollViewProxy) -> some View {
        if let note = self.overview.earlierCleansNote {
            Button(note) {
                self.showLastCleaned(scroll)
            }
            .buttonStyle(.link)
            .help("Show the last item cleaned")
            // The link style is spoken as a link, which opens something.
            .accessibilityRemoveTraits(.isLink)
            .accessibilityAddTraits(.isButton)
        }
    }

    private func showLastCleaned(_ scroll: ScrollViewProxy) {
        guard let item = self.overview.selectLastCleaned() else {
            return
        }

        withAnimation(Motion.animation(.easeInOut(duration: 0.4))) {
            scroll.scrollTo(item)
        }
        self.spoken = item
    }
}

/// Things the scan skipped and why, in the script's words, in yellow so
/// they aren't missed.
struct WarningsNoteView: View {
    let warnings: [String]
    @State private var expanded = false // swiftlint:disable:this unused_declaration - used as $expanded

    var body: some View {
        DisclosureGroup(isExpanded: self.$expanded) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(self.warnings.enumerated()), id: \.offset) { _, warning in
                    Text(warning).font(.caption).textSelection(.enabled)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
        } label: {
            Label {
                Text(self.warnings.count == 1 ? "1 note from the scan" : "\(self.warnings.count) notes from the scan")
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.black, StatusColor.caution.color)
            }
            .font(.callout)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(StatusColor.caution.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(StatusColor.caution.color.opacity(0.5)))
    }
}

/// The Trash toggle, what is marked, and the button that cleans it.
struct OverviewFooterView: View {
    @Environment(OverviewViewModel.self) private var overview
    @Environment(ScanModel.self) private var scan
    @Environment(MarksModel.self) private var marks
    @Environment(CleaningModel.self) private var cleaning

    var body: some View {
        GeometryReader { proxy in
            self.bar(wide: proxy.size.width >= 640)
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .frame(height: 32)
    }

    private func bar(wide: Bool) -> some View {
        @Bindable var cleaning = self.cleaning
        let rows = self.marks.markedRows(in: self.overview.family)
        let note = MarkedNote(rows, elsewhere: self.marks.markedRows(in: nil).count - rows.count)
        return HStack(spacing: 14) {
            Toggle(wide ? "Move to Trash, so anything can be put back" : "Move to Trash", isOn: $cleaning.moveToTrash)
                .toggleStyle(.checkbox)
                .font(.callout)
                .foregroundStyle(.muted)
                .lineLimit(1)
                .help("Off deletes for good, after asking")
            Spacer(minLength: 0)
            Text(wide ? note.text : note.shortText)
                .font(.callout)
                .monospacedDigit()
                .foregroundStyle(.muted)
                .lineLimit(1)
                .inPlaceAtOnce(as: note.text)
                .accessibilityLabel(note.text)
            Button(note.button) {
                Task {
                    await self.overview.clean(rows.map(\.item))
                }
            }
            .buttonStyle(.prominentAction)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
            .disabled(rows.isEmpty || self.scan.isScanning || self.scan.isCleaning)
            .layoutPriority(1)
        }
    }
}
