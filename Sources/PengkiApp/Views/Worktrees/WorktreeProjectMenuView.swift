import PengkiKit
import SwiftUI

/// The header's menu that shows one project's worktrees, or all of them. It
/// says which, or is a symbol where the header has no room for a name.
struct WorktreeProjectMenuView: View {
    @Environment(WorktreesViewModel.self) private var worktrees
    /// The widest it gets with a name; nil for the symbol.
    let maxWidth: CGFloat?

    var body: some View {
        @Bindable var worktrees = self.worktrees
        let projects = self.worktrees.projects
        let shown = projects.chosen?.name ?? "All Projects"
        Menu {
            Picker("Project", selection: $worktrees.project) {
                Text("All Projects").tag(String?.none)
                Divider()
                ForEach(projects.all) { project in
                    Text("\(project.name), \(SizeText.of(kilobytes: project.kilobytes))")
                        .tag(String?.some(project.path))
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            HStack(spacing: 6) {
                if self.maxWidth == nil {
                    // VoiceOver reads a menu's own label, not one set on it.
                    HeaderSymbolView(name: "line.3.horizontal.decrease")
                        .accessibilityHidden(false)
                        .accessibilityLabel(shown)
                } else {
                    Text(shown)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Image(systemName: "chevron.down")
                        .imageScale(.small)
                        .fontWeight(.semibold)
                        .foregroundStyle(.muted)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: self.maxWidth)
            .frame(height: CenterHeaderView.controlHeight)
            .contentShape(.capsule)
        }
        // A menu drawn as a glass button is flat gray in light mode, unlike the
        // buttons beside it.
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
        .help("Show one project's worktrees, or all of them")
    }
}
