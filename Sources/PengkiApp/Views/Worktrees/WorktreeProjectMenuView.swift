import PengkiKit
import SwiftUI

/// The header's menu that shows one project's worktrees, or all of them. It
/// says which, or is a symbol where the header has no room for a name.
struct WorktreeProjectMenuView: View {
    @Environment(WorktreesViewModel.self) private var worktrees
    let fit: CenterHeaderView.Fit

    var body: some View {
        @Bindable var worktrees = self.worktrees
        let projects = self.worktrees.projects
        let shown = ProjectMenuName(projects.chosen?.name ?? "All Projects")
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
            HStack(spacing: shown.spacing) {
                if self.fit.projectMenu == nil {
                    // VoiceOver reads a menu's own label, not one set on it.
                    HeaderSymbolView(name: "line.3.horizontal.decrease")
                        .accessibilityHidden(false)
                        .accessibilityLabel(shown.text)
                } else {
                    // Cut only without the room, and then the list has it whole.
                    Text(shown.text)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .fixedSize(horizontal: self.fit.names(shown.text), vertical: false)
                    Image(systemName: "chevron.down")
                        .imageScale(.small)
                        .fontWeight(.semibold)
                        .foregroundStyle(.muted)
                        .frame(width: shown.chevronWidth)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, shown.padding)
            .frame(maxWidth: self.fit.projectMenu)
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
