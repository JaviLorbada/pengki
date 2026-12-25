import PengkiKit
import SwiftUI

/// Installs the command line tool the app carries, and says how to put its
/// folder on the `PATH`. The app can't see whether it's there already: opened
/// from Finder it gets macOS's own `PATH`, not the one a shell sets up. Then
/// the skill, for each coding agent on this Mac.
struct CommandLineSettingsView: View {
    @Environment(CommandLineToolViewModel.self) private var tool
    @Environment(\.appearsActive) private var appearsActive

    var body: some View {
        let tool = self.tool
        let cliName = ProductInfo.cliName
        Form {
            Section {
                LabeledContent("Command line tool") {
                    LinkButtonView(part: .tool, status: tool.status, install: tool.install, remove: tool.remove)
                }
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    Text(tool.status.note(for: .tool))
                        .settingsFooter()
                    if let error = tool.error {
                        SettingsErrorView(text: error)
                    }
                }
            }
            if tool.status == .linked {
                Section {
                    Text(verbatim: #"export PATH="$HOME/.local/bin:$PATH""#)
                        .monospaced()
                        .textSelection(.enabled)
                } header: {
                    Text("If Terminal doesn't find \(cliName)")
                } footer: {
                    Text(
                        "Then ~/.local/bin isn't on your PATH. Add this line at the end of ~/.zshrc, or of your own "
                            + "shell's startup file, and open a new Terminal window.",
                    )
                    .settingsFooter()
                }
            }
            if !tool.skills.isEmpty {
                Section {
                    ForEach(tool.skills, id: \.agent) { agent, status in
                        LabeledContent {
                            LinkButtonView(
                                part: .skill(for: agent),
                                status: status,
                                install: { tool.install(for: agent) },
                                remove: { tool.remove(for: agent) },
                            )
                        } label: {
                            Text(agent.name)
                            Text(status.note(for: .skill(for: agent)))
                        }
                    }
                } header: {
                    Text("Coding agents")
                } footer: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(
                            "With the skill, an agent asks \(cliName) what takes up space and leaves the cleaning "
                                + "to you.",
                        )
                        .settingsFooter()
                        if tool.skillsNeedTool {
                            Text("The skill runs \(cliName), so install the command line tool too.")
                                .settingsFooter()
                        }
                        if let error = tool.skillError {
                            SettingsErrorView(text: error)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        // The links can change in Terminal while Settings is in the back.
        .onChange(of: self.appearsActive, initial: true) { tool.refresh() }
    }
}

/// Install, or Remove once the link is this app's.
private struct LinkButtonView: View {
    let part: LinkedPart
    let status: LinkStatus
    let install: () -> Void
    let remove: () -> Void

    var body: some View {
        if self.status == .linked {
            Button("Remove", action: self.remove)
                .accessibilityLabel(self.part.spoken("Remove"))
        } else {
            Button("Install", action: self.install)
                .accessibilityLabel(self.part.spoken("Install"))
                .disabled(!self.status.canInstall)
        }
    }
}
