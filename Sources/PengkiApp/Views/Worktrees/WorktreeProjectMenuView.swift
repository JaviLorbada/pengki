import PengkiKit
import SwiftUI

/// The header's menu that shows one project's worktrees, or all of them. It
/// says which, or is a symbol where the header has no room for the whole name.
/// The symbol looks on while one is chosen.
struct WorktreeProjectMenuView: View {
    @Environment(WorktreesViewModel.self) private var worktrees
    @Environment(\.appearsActive) private var appearsActive
    let fit: CenterHeaderView.Fit

    var body: some View {
        @Bindable var worktrees = self.worktrees
        let projects = self.worktrees.projects
        let shown = ProjectMenuName(projects.chosen?.name ?? "All Projects")
        let isNamed = self.fit.names(shown.text)
        let look = ProjectMenuLook(
            isChosen: projects.chosen != nil,
            isNamed: isNamed,
            appearsActive: self.appearsActive,
        )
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
                if isNamed {
                    Text(shown.text).fixedSize()
                    Image(systemName: "chevron.down")
                        .imageScale(.small)
                        .fontWeight(.semibold)
                        .foregroundStyle(.muted)
                        .frame(width: shown.chevronWidth)
                        .accessibilityHidden(true)
                } else {
                    // VoiceOver reads a menu's own label, not one set on it.
                    HeaderSymbolView(name: "line.3.horizontal.decrease")
                        .accessibilityHidden(false)
                        .accessibilityLabel(shown.text)
                        .foregroundStyle(look.symbol)
                }
            }
            .padding(.horizontal, shown.padding)
            .frame(height: CenterHeaderView.controlHeight)
            .contentShape(.capsule)
        }
        // A menu drawn as a glass button is flat gray in light mode, unlike the
        // buttons beside it.
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .glassEffect(.regular.tint(look.tint).interactive(), in: .capsule)
        .help("Show one project's worktrees, or all of them")
    }
}
