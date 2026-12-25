import PengkiKit
import SwiftUI

/// Installs the command line tool the app carries, and says how to put its
/// folder on the `PATH`. The app can't see whether it's there already: opened
/// from Finder it gets macOS's own `PATH`, not the one a shell sets up.
struct CommandLineSettingsView: View {
    @Environment(CommandLineToolViewModel.self) private var tool
    @Environment(\.appearsActive) private var appearsActive

    var body: some View {
        let tool = self.tool
        Form {
            Section {
                LabeledContent("Command line tool") {
                    if tool.status == .linked {
                        Button("Remove") {
                            tool.remove()
                        }
                    } else {
                        Button("Install") {
                            tool.install()
                        }
                        .disabled(!tool.status.canInstall)
                    }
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
                    Text("If Terminal doesn't find \(ProductInfo.cliName)")
                } footer: {
                    Text(
                        "Then ~/.local/bin isn't on your PATH. Add this line at the end of ~/.zshrc, or of your own "
                            + "shell's startup file, and open a new Terminal window.",
                    )
                    .settingsFooter()
                }
            }
        }
        .formStyle(.grouped)
        // The link can change in Terminal while Settings is in the back.
        .onChange(of: self.appearsActive, initial: true) { tool.refresh() }
    }
}
