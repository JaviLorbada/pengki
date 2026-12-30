import PengkiKit
import SwiftUI

/// Settings' Items tab: which items the window's scans look for.
struct ItemSettingsView: View {
    @Environment(Preferences.self) private var preferences

    var body: some View {
        let preferences = self.preferences
        Form {
            ForEach(Family.allCases) { family in
                Section(family.name) {
                    ForEach(family.items) { item in
                        Toggle(item.name, isOn: Binding(
                            get: { !preferences.skippedItems.contains(item) },
                            set: { scanned in
                                if scanned {
                                    preferences.skippedItems.remove(item)
                                } else {
                                    preferences.skippedItems.insert(item)
                                }
                            },
                        ))
                        .help(item.whatHappens)
                    }
                }
            }
            Section {} footer: {
                Text(
                    "Items turned off are left out of the window's scans, from the next one. The command line has "
                        + "its own --skip.",
                )
                .settingsFooter()
            }
        }
        .formStyle(.grouped)
    }
}
