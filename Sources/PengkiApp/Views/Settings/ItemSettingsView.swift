import PengkiKit
import SwiftUI

/// Settings' Items tab: which items the window's scans look for, each with
/// what it is and what cleaning it does in a line under its name. The names
/// alone, such as "Shared Xcode compilation cache", say nothing to most people.
struct ItemSettingsView: View {
    @Environment(Preferences.self) private var preferences

    var body: some View {
        let preferences = self.preferences
        Form {
            // First, or "The next build is slower" reads as what the switch does.
            Section {} footer: {
                Text(
                    "\(ProductInfo.name) looks for what is on, from the next scan. Under each: what it is, and what "
                        + "happens after a clean.",
                )
                .settingsFooter()
            }
            ForEach(Family.allCases) { family in
                Section(family.name) {
                    ForEach(family.items) { item in
                        Toggle(isOn: Binding(
                            get: { !preferences.skippedItems.contains(item) },
                            set: { scanned in
                                if scanned {
                                    preferences.skippedItems.remove(item)
                                } else {
                                    preferences.skippedItems.insert(item)
                                }
                            },
                        )) {
                            Text(item.name)
                            Text(item.summary).foregroundStyle(.muted)
                        }
                        .help(item.whatHappens)
                    }
                }
            }
            Section {} footer: {
                Text("The command line has its own --skip.").settingsFooter()
            }
        }
        .formStyle(.grouped)
    }
}
