import PengkiKit
import SwiftUI

// The git worktrees found through the project folders: those of the
// repositories in them, and those in a folder of worktrees. Pengki lists
// them all and removes one only when asked: with git's own `worktree remove`
// when nothing in it would be lost, otherwise to the Trash.

struct WorktreesView: View {
    var body: some View {
        ScrollView { WorktreesContentView() }
    }
}

struct WorktreesContentView: View {
    @Environment(ScanModel.self) private var scan
    @Environment(WorktreesViewModel.self) private var model
    @AccessibilityFocusState private var spoken: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            WorktreesNoticeView()
            ExtrasCardView(
                title: "Worktrees",
                note: "found through your project folders",
            ) {
                if let worktrees = scan.extras?.worktrees, !worktrees.isEmpty {
                    let largest = Double(worktrees.map(\.kilobytes).max() ?? 1)
                    VStack(spacing: 0) {
                        ForEach(worktrees) { worktree in
                            DividedRowView {
                                WorktreeRowView(worktree: worktree, largest: largest)
                                    .accessibilityFocused(self.$spoken, equals: worktree.id)
                            }
                        }
                    }
                    .listKeys(
                        "Worktrees",
                        chosen: self.model.selectedPath,
                        spoken: self.$spoken,
                        move: self.model.select,
                    )
                } else {
                    EmptyExtrasRowView(
                        text: self.scan.isLoadingWorktrees ? "Listing worktrees…" : "No worktrees found.",
                    )
                }
            }
            Text(self.isEmpty ? WorktreeWords.whereFound : self.worktrees.removalRule)
                .font(.callout)
                .foregroundStyle(.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 18)
    }

    /// The worktrees listed, none before the first listing.
    private var worktrees: [GitWorktree] {
        self.scan.extras?.worktrees ?? []
    }

    /// Listed, and none found.
    private var isEmpty: Bool {
        !self.scan.isLoadingWorktrees && (self.scan.extras?.worktrees.isEmpty ?? false)
    }
}

struct WorktreeRowView: View {
    @Environment(WindowViewModel.self) private var window
    @Environment(WorktreesViewModel.self) private var worktrees
    @Environment(\.extrasColumns) private var columns
    let worktree: GitWorktree
    let largest: Double

    var body: some View {
        let badge = self.worktree.badge(staleDays: self.worktrees.staleDays)
        let selected = self.window.screen == .worktrees && self.worktrees.current?.id == self.worktree.id
        let tint = StatusColor(self.worktree).color
        HStack(spacing: 12) {
            DotView(color: tint)
            RowWordsView(name: self.worktree.name) {
                if let badge {
                    BadgeView(text: badge, status: .flagged).help(badge).rowReason()
                }
                if self.worktree.wouldLose == nil || badge != nil {
                    RowDetailView(text: self.worktree.caption)
                } else {
                    // What only it has is what the row is there to say.
                    Text(self.worktree.caption).font(.caption).foregroundStyle(.muted).rowReason()
                }
            }
            if self.columns.showsDate {
                Text(self.worktree.lastCommitText)
                    .font(.callout)
                    .foregroundStyle(.muted)
                    .lineLimit(1)
                    .frame(width: 140, alignment: .leading)
            }
            if self.columns.showsBar {
                ThinBarView(fraction: Double(self.worktree.kilobytes) / max(self.largest, 1), color: tint)
                    .frame(width: 100)
            }
            Text(SizeText.of(kilobytes: self.worktree.kilobytes))
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .frame(width: 64, alignment: .trailing)
            Group {
                if self.columns == .compact {
                    Button("Remove Worktree", systemImage: "trash") {
                        self.askToRemove()
                    }
                    .labelStyle(.iconOnly)
                } else {
                    Button("Remove Worktree") {
                        self.askToRemove()
                    }
                }
            }
            .disabled(self.worktrees.removalBlock != nil)
            .help(Text(self.worktrees.removalBlock ?? "Remove Worktree"))
            .controlSize(.small)
            .rowControl()
            .frame(width: self.columns == .compact ? 28 : 128, alignment: .trailing)
        }
        .selectableRow(
            selected: selected,
            label: self.worktree.accessibilityLabel(staleDays: self.worktrees.staleDays),
        ) {
            self.worktrees.select(self.worktree)
        }
    }

    private func askToRemove() {
        Task {
            await self.worktrees.askToRemove(self.worktree)
        }
    }
}

struct WorktreeInspectorView: View {
    @Environment(WorktreesViewModel.self) private var worktrees
    @Environment(ScanModel.self) private var scan

    var body: some View {
        if let worktree = worktrees.current {
            // Scrolls, so the column never asks the window for the height of its text.
            ScrollView {
                WorktreeDetailsView(worktree: worktree)
            }
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            .safeAreaBar(edge: .bottom) {
                let blocked = self.worktrees.removalBlock
                Button("Remove Worktree") {
                    Task {
                        await self.worktrees.askToRemove(worktree)
                    }
                }
                .buttonStyle(.prominentAction)
                .controlSize(.large)
                .disabled(blocked != nil)
                .help(
                    Text(blocked ?? (worktree.wouldLose == nil
                            ? "Removes it with git; the branch stays."
                            : "Says what would be lost, then moves it to the Trash.")),
                )
                .frame(maxWidth: .infinity)
                .padding(18)
            }
        } else {
            ContentUnavailableView(
                "No worktree",
                systemImage: "arrow.triangle.branch",
                description: Text(self.scan.isLoadingWorktrees ? "Listing worktrees…" : "No worktrees found."),
            )
        }
    }
}

/// What the inspector says about one worktree.
struct WorktreeDetailsView: View {
    @Environment(WorktreesViewModel.self) private var worktrees
    @Environment(ScanModel.self) private var scan
    let worktree: GitWorktree

    var body: some View {
        let losesNothing = self.worktree.wouldLose == nil
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 7) {
                DotView(color: StatusColor(self.worktree).color)
                EyebrowView(text: "Git worktree")
            }
            Text(self.worktree.name).font(.title3.weight(.semibold))
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(SizeText.of(kilobytes: self.worktree.kilobytes))
                    .font(.largeTitle.weight(.bold))
                    .monospacedDigit()
                Text(losesNothing ? "nothing to lose" : "something to lose")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(losesNothing ? AnyShapeStyle(StatusColor.flagged.words) : AnyShapeStyle(.muted))
            }
            InspectorSectionView("Repository") {
                Text("\(self.worktree.repositoryName), " + (self.worktree.branch.map { "branch \($0)" } ?? "detached"))
                Text(self.scan.tilde(self.worktree.repository))
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
            }
            InspectorSectionView("Where") {
                Text(self.scan.tilde(self.worktree.path))
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
                Button("Reveal in Finder") {
                    self.worktrees.reveal(self.worktree)
                }
                .buttonStyle(.link)
            }
            InspectorSectionView("What happens") {
                Text(self.worktree.whatHappens)
            }
            if let ignored = self.worktree.ignoredFilesList {
                InspectorSectionView("Files git ignores") {
                    Text(ignored)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                }
            }
            if self.worktree.showsCommand {
                InspectorSectionView("Runs") {
                    Text(self.scan.policy.map { self.worktree.removalCommand(policy: $0) } ?? "")
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, WindowLayout.inspectorTopPadding)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

enum WorktreeWords {
    /// Where worktrees are found, said under the list when none were.
    static let whereFound = "Worktrees show through their repositories in your project folders, wherever they "
        + "live. If a tool keeps its worktrees in a folder of its own, add that folder in Settings > Folders."

    /// The screen's subtitle and the sidebar row's help: those with nothing to
    /// lose, then the others: "1.2 GB in 2 worktrees with nothing to lose. 1.9 GB
    /// in 3 more." With none, the list itself says so.
    static func summary(_ worktrees: [GitWorktree]) -> String {
        let removable = worktrees.filter { $0.wouldLose == nil }
        let others = worktrees.filter { $0.wouldLose != nil }
        switch (removable.isEmpty, others.isEmpty) {
        case (true, true):
            return "Nothing to remove."
        case (true, false):
            return "\(self.size(others)) in \(self.count(others)). "
                + "\(others.count == 1 ? "It has" : "They have") something to lose."
        case (false, true):
            return "\(self.size(removable)) in \(self.count(removable)) with nothing to lose."
        case (false, false):
            return "\(self.size(removable)) in \(self.count(removable)) with nothing to lose. "
                + "\(self.size(others)) in \(others.count) more."
        }
    }

    private static func size(_ worktrees: [GitWorktree]) -> String {
        SizeText.of(kilobytes: worktrees.reduce(0) { $0 + $1.kilobytes })
    }

    private static func count(_ worktrees: [GitWorktree]) -> String {
        worktrees.count == 1 ? "1 worktree" : "\(worktrees.count) worktrees"
    }
}
