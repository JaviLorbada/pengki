import PengkiKit
import SwiftUI

// The git worktrees found through the project folders: those of the
// repositories in them, and those in a folder of worktrees. Pengki lists
// them all and removes one only when asked, with git's own `worktree
// remove`, and only when nothing in it would be lost.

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
            ExtrasCardView(
                title: "Worktrees",
                note: "found through your project folders",
                rowCount: self.scan.extras?.worktrees.count ?? 0,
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
        let kept = self.worktree.keptBecause
        let badge = self.worktree.badge(staleDays: self.worktrees.staleDays)
        let selected = self.window.screen == .worktrees && self.worktrees.current?.id == self.worktree.id
        let tint = StatusColor(self.worktree).color
        HStack(spacing: 12) {
            DotView(color: tint)
            // The reason or the branch gives way first, then the flag, then
            // the name truncates.
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(self.worktree.name).fontWeight(.medium).lineLimit(1).truncationMode(.middle).layoutPriority(2)
                if let badge {
                    BadgeView(text: badge, status: .flagged).help(badge).layoutPriority(1)
                }
                Text(self.worktree.caption)
                    .font(.caption)
                    .foregroundStyle(.muted)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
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
                if kept != nil {
                    Color.clear
                } else if self.columns == .compact {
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
        self.worktrees.askToRemove(self.worktree)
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
                let blocked = self.worktrees.removalBlock(for: worktree)
                Button("Remove Worktree") {
                    self.worktrees.askToRemove(worktree)
                }
                .buttonStyle(.prominentAction)
                .controlSize(.large)
                .disabled(blocked != nil)
                .help(Text(blocked ?? "Removes it with git; the branch stays."))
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
        let kept = self.worktree.keptBecause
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
                Text(kept == nil ? "nothing to lose" : "keeps work")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(kept == nil ? AnyShapeStyle(StatusColor.flagged.color) : AnyShapeStyle(.muted))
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
            InspectorSectionView(kept == nil ? "What happens" : "Why it stays") {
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

struct RemoveWorktreeSheetView: View {
    @Environment(WorktreesViewModel.self) private var worktrees
    @Environment(ScanModel.self) private var scan
    @Environment(\.dismiss) private var dismiss
    let worktree: GitWorktree

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(self.worktree.removalTitle)
                .font(.title3.weight(.semibold))
            Text(self.worktree.removalText)
                .foregroundStyle(.muted)
                .fixedSize(horizontal: false, vertical: true)
            if self.worktree.showsCommand {
                DevelopmentNoteView()
                VStack(alignment: .leading, spacing: 5) {
                    EyebrowView(text: "Runs")
                    Text(self.scan.policy.map { self.worktree.removalCommand(policy: $0) } ?? "")
                        .font(.callout.monospaced())
                        .textSelection(.enabled)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 8))
                }
            }
            if let error = worktrees.removal.error {
                Label(error, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(StatusColor.flagged.color)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                if self.worktrees.removal.isRemoving {
                    ProgressView().controlSize(.small)
                    Text("Removing…").foregroundStyle(.muted)
                }
                Spacer()
                Button(self.worktree.showsCommand ? "Cancel" : "OK", role: .cancel) {
                    self.worktrees.removal.clearError()
                    self.dismiss()
                }
                .keyboardShortcut(self.worktree.showsCommand ? .cancelAction : .defaultAction)
                if self.worktree.showsCommand {
                    Button("Remove Worktree", role: .destructive) {
                        Task {
                            await self.worktrees.remove(self.worktree)
                        }
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled(self.worktrees.removal.isRemoving || self.worktrees.removalBlock != nil)
                }
            }
        }
        .padding(20)
        .frame(width: 460)
        .interactiveDismissDisabled(self.worktrees.removal.isRemoving)
    }
}

enum WorktreeWords {
    /// Where worktrees are found, said under the list when none were.
    static let whereFound = "Worktrees show through their repositories in your project folders, wherever they "
        + "live. If a tool keeps its worktrees in a folder of its own, add that folder in Settings > Folders."

    /// The screen's subtitle and the sidebar row's help: what can go, then what
    /// stays. "1.2 GB in 2 worktrees with nothing to lose. 3 more, 1.9 GB,
    /// keep work, so they stay." With none, the list itself says so.
    static func summary(_ worktrees: [GitWorktree]) -> String {
        let removable = worktrees.filter { $0.keptBecause == nil }
        let kept = worktrees.filter { $0.keptBecause != nil }
        let stays = kept.count == 1 ? "keeps work, so it stays" : "keep work, so they stay"
        switch (removable.isEmpty, kept.isEmpty) {
        case (true, true):
            return "Nothing to remove."
        case (true, false):
            return "\(self.size(kept)) in \(self.count(kept)). \(kept.count == 1 ? "It" : "They") \(stays)."
        case (false, true):
            return "\(self.size(removable)) in \(self.count(removable)) with nothing to lose."
        case (false, false):
            return "\(self.size(removable)) in \(self.count(removable)) with nothing to lose. "
                + "\(kept.count) more, \(self.size(kept)), \(stays)."
        }
    }

    private static func size(_ worktrees: [GitWorktree]) -> String {
        SizeText.of(kilobytes: worktrees.reduce(0) { $0 + $1.kilobytes })
    }

    private static func count(_ worktrees: [GitWorktree]) -> String {
        worktrees.count == 1 ? "1 worktree" : "\(worktrees.count) worktrees"
    }
}
