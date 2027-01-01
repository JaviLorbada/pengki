import PengkiKit
import SwiftUI

// The Android Studio screens: its installs, the SDK and emulators, and
// Gradle's shared caches. Listed for a look; only Gradle's folders go to the
// Trash from here.

struct AndroidStudiosView: View {
    var body: some View {
        ScrollView { AndroidStudiosContentView() }
    }
}

struct AndroidSDKView: View {
    var body: some View {
        ScrollView { AndroidSDKContentView() }
    }
}

struct AndroidStudiosContentView: View {
    @Environment(ScanModel.self) private var scan

    var body: some View {
        AndroidScreenView("Android Studio versions") { spoken in
            AndroidCardView(
                title: "Android Studio",
                note: "",
                entries: self.scan.android?.studios ?? [],
                empty: "No Android Studio found in the applications folders.",
                spoken: spoken,
            )
        }
    }
}

struct AndroidSDKContentView: View {
    @Environment(AndroidViewModel.self) private var android
    @Environment(ScanModel.self) private var scan

    var body: some View {
        let android = self.scan.android
        AndroidScreenView("SDK and emulators") { spoken in
            AndroidCardView(
                title: "Emulators",
                note: "flagged after \(self.android.staleDays) days unchanged",
                entries: android?.emulators ?? [],
                empty: "No emulators in ~/.android/avd.",
                spoken: spoken,
            )
            AndroidCardView(
                title: "System images",
                note: "flagged after \(self.android.staleDays) days without an emulator run",
                entries: android?.systemImages ?? [],
                empty: "No system images in the SDK.",
                spoken: spoken,
            )
            AndroidCardView(
                title: "Platforms",
                note: "",
                entries: android?.platforms ?? [],
                empty: "No platforms in the SDK.",
                spoken: spoken,
            )
            AndroidCardView(
                title: "Build tools",
                note: "",
                entries: android?.buildTools ?? [],
                empty: "No build tools in the SDK.",
                spoken: spoken,
            )
            AndroidCardView(
                title: "Everything else in the SDK",
                note: "",
                entries: android?.otherSDKParts ?? [],
                empty: android?.sdk == nil ? "No SDK in ~/Library/Android/sdk." : "Nothing else.",
                spoken: spoken,
            )
        }
    }
}

/// The cards of an Android screen, one list for the keyboard, the arrows
/// going from one card into the next, and the promise under them.
struct AndroidScreenView<Cards: View>: View {
    @Environment(AndroidViewModel.self) private var android
    @AccessibilityFocusState private var spoken: String?
    /// What VoiceOver calls the list.
    let label: String
    /// What it says under them.
    let footer: String
    /// The cards, each row bound to VoiceOver's place in the list.
    @ViewBuilder let cards: (AccessibilityFocusState<String?>.Binding) -> Cards

    init(
        _ label: String,
        footer: String = "\(ProductInfo.name) only lists these. Remove them from Android Studio, or in Finder.",
        @ViewBuilder cards: @escaping (AccessibilityFocusState<String?>.Binding) -> Cards,
    ) {
        self.label = label
        self.footer = footer
        self.cards = cards
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 14) {
                self.cards(self.$spoken)
            }
            .listKeys(self.label, chosen: self.android.chosen, spoken: self.$spoken, move: self.android.select)
            Text(self.footer)
                .font(.callout)
                .foregroundStyle(.muted)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 18)
    }
}

struct AndroidCardView: View {
    @Environment(ScanModel.self) private var scan
    let title: String
    let note: String
    let entries: [AndroidEntry]
    let empty: String
    /// VoiceOver's place in the screen's list.
    let spoken: AccessibilityFocusState<String?>.Binding

    var body: some View {
        ExtrasCardView(title: self.title, note: self.note) {
            if self.entries.isEmpty {
                EmptyExtrasRowView(
                    text: self.scan.isLoadingAndroid && self.scan.android == nil ? "Listing…" : self.empty,
                )
            } else {
                let largest = Double(entries.map(\.kilobytes).max() ?? 1)
                ForEach(self.entries) { entry in
                    DividedRowView {
                        AndroidRowView(entry: entry, largest: largest)
                            .accessibilityFocused(self.spoken, equals: entry.path)
                    }
                }
            }
        }
    }
}

struct AndroidRowView: View {
    @Environment(AndroidViewModel.self) private var android
    @Environment(\.extrasColumns) private var columns
    let entry: AndroidEntry
    let largest: Double

    var body: some View {
        let badge = self.entry.badge(staleDays: self.android.staleDays)
        let selected = self.android.current?.path == self.entry.path
        let tint = StatusColor(self.entry, staleDays: self.android.staleDays).color
        HStack(spacing: 12) {
            DotView(color: tint)
            RowWordsView(name: self.entry.title) {
                if let badge {
                    BadgeView(text: badge, status: .flagged).rowReason()
                } else if !self.entry.detail.isEmpty {
                    RowDetailView(text: self.entry.detail)
                }
            }
            if self.columns.showsDate {
                Text(AndroidWords.lastUse(self.entry) ?? "")
                    .font(.callout)
                    .foregroundStyle(.muted)
                    .lineLimit(1)
                    .frame(width: 120, alignment: .leading)
            }
            if self.columns.showsBar {
                ThinBarView(fraction: Double(self.entry.kilobytes) / max(self.largest, 1), color: tint)
                    .frame(width: 100)
            }
            Text(SizeText.of(kilobytes: self.entry.kilobytes))
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .frame(width: 64, alignment: .trailing)
            Group {
                if self.entry.kind == .gradleCache {
                    self.button("Move to Trash", symbol: "trash", block: self.android.removalBlock) {
                        Task {
                            await self.android.askToRemove(self.entry)
                        }
                    }
                } else {
                    self.button("Reveal in Finder", symbol: "folder") {
                        self.android.reveal(self.entry)
                    }
                }
            }
            .rowControl()
        }
        .selectableRow(
            selected: selected,
            label: "\(self.entry.title), \(SizeText.of(kilobytes: self.entry.kilobytes))"
                + (badge.map { ", \($0)" } ?? ""),
        ) {
            self.android.select(self.entry)
        }
        .contextMenu {
            // The other rows have a button for it.
            if self.entry.kind == .gradleCache {
                Button("Reveal in Finder") {
                    self.android.reveal(self.entry)
                }
            }
        }
    }

    /// Its symbol alone in a narrow window. `block` says why it is off.
    @ViewBuilder
    private func button(
        _ title: LocalizedStringResource,
        symbol: String,
        block: LocalizedStringResource? = nil,
        action: @escaping @MainActor () -> Void,
    ) -> some View {
        let button = Button(action: action) {
            Label { Text(title) } icon: { Image(systemName: symbol) }
        }
        .controlSize(.small)
        .disabled(block != nil)
        .help(Text(block ?? title))
        if self.columns == .compact {
            button.labelStyle(.iconOnly)
        } else {
            button.labelStyle(.titleOnly).frame(width: 118, alignment: .trailing)
        }
    }
}

// MARK: Inspector

struct AndroidInspectorView: View {
    @Environment(AndroidViewModel.self) private var android
    @Environment(ScanModel.self) private var scan

    var body: some View {
        if let entry = android.current {
            // Scrolls, so the column never asks the window for the height of its text.
            ScrollView {
                AndroidDetailsView(entry: entry)
            }
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            .safeAreaBar(edge: .bottom) {
                Group {
                    if entry.kind == .gradleCache {
                        Button("Move to Trash") {
                            Task {
                                await self.android.askToRemove(entry)
                            }
                        }
                        .buttonStyle(.prominentAction)
                        .disabled(self.android.removalBlock != nil)
                        .help(Text(self.android.removalBlock ?? "Move to Trash"))
                    } else {
                        Button("Reveal in Finder") {
                            self.android.reveal(entry)
                        }
                        .buttonStyle(.glass)
                    }
                }
                .controlSize(.large)
                .frame(maxWidth: .infinity)
                .padding(18)
            }
        } else {
            ContentUnavailableView(
                "Nothing here",
                systemImage: "shippingbox",
                description: Text(
                    self.scan.isLoadingAndroid ? "Listing…" : "Android Studio keeps nothing here.",
                ),
            )
        }
    }
}

/// What the inspector says about one Android entry.
struct AndroidDetailsView: View {
    @Environment(AndroidViewModel.self) private var android
    @Environment(ScanModel.self) private var scan
    let entry: AndroidEntry

    var body: some View {
        let badge = self.entry.badge(staleDays: self.android.staleDays)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 7) {
                DotView(color: StatusColor(self.entry, staleDays: self.android.staleDays).color)
                EyebrowView(text: AndroidWords.kind(self.entry.kind))
            }
            Text(self.entry.title).font(.title3.weight(.semibold))
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(SizeText.of(kilobytes: self.entry.kilobytes))
                    .font(.largeTitle.weight(.bold))
                    .monospacedDigit()
                Text(badge ?? AndroidWords.state(self.entry))
                    .font(.callout.weight(.medium))
                    .foregroundStyle(badge == nil ? AnyShapeStyle(.muted) : AnyShapeStyle(StatusColor.flagged.words))
            }
            VStack(alignment: .leading, spacing: 5) {
                InspectorSectionView("Where") {
                    Text(self.scan.tilde(self.entry.path))
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                    if !self.entry.detail.isEmpty, self.entry.kind != .gradleCache {
                        Text(self.entry.detail)
                    }
                }
                // Outside the section, whose muted text would hide that it's a link.
                if self.entry.kind == .gradleCache {
                    Button("Reveal in Finder") {
                        self.android.reveal(self.entry)
                    }
                    .buttonStyle(.link)
                    .font(.callout)
                }
            }
            if let usage = AndroidWords.usage(entry, staleDays: android.staleDays) {
                InspectorSectionView(badge == nil ? "Usage" : "Why it is flagged") { Text(usage) }
            }
            InspectorSectionView(self.entry.kind == .gradleCache ? "What happens" : "To remove it") {
                Text(AndroidWords.removal(self.entry))
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, WindowLayout.inspectorTopPadding)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

/// The words the Android screens use.
enum AndroidWords {
    static func kind(_ kind: AndroidEntry.Kind) -> String {
        switch kind {
        case .studio:
            "Android Studio"
        case .systemImage:
            "System image"
        case .platform:
            "SDK platform"
        case .buildTools:
            "Build tools"
        case .sdkPart:
            "SDK"
        case .emulator:
            "Emulator"
        case .gradleCache:
            "Gradle cache"
        }
    }

    static func state(_ entry: AndroidEntry) -> String {
        switch entry.kind {
        case .studio:
            "installed"
        case .systemImage,
             .emulator:
            "in use"
        default:
            "on disk"
        }
    }

    /// "used 2026-10-20" for what is flagged by date, "opened ..." for an install.
    static func lastUse(_ entry: AndroidEntry) -> String? {
        switch entry.kind {
        case .studio:
            entry.lastUsed.map { "opened \(DayFormat.utc($0))" } ?? "last opened unknown"
        case .systemImage,
             .emulator:
            entry.lastUsed.map { "used \(DayFormat.utc($0))" }
        default:
            nil
        }
    }

    static func usage(_ entry: AndroidEntry, staleDays: Int) -> String? {
        switch entry.kind {
        case .emulator:
            guard let days = entry.daysUnused(), let used = entry.lastUsed else {
                return nil
            }

            return "Its disk images last changed \(DayFormat.utc(used)), \(days == 1 ? "1 day" : "\(days) days") ago. "
                + "Running an emulator changes them, so it is flagged after \(staleDays) days."
        case .systemImage:
            let count = entry.emulatorCount ?? 0
            let emulators = switch count {
            case 0:
                "No emulator runs on it."
            case 1:
                "1 emulator runs on it."
            default:
                "\(count) emulators run on it."
            }
            guard let days = entry.daysUnused() else {
                return emulators
            }

            return "\(emulators) It or an emulator on it last changed \(days == 1 ? "1 day" : "\(days) days") ago; "
                + "it is flagged after \(staleDays) days."
        case .studio:
            return entry.lastUsed.map { "Last opened \(DayFormat.utc($0))." } ?? "Spotlight doesn't know when it was "
                + "last opened."
        default:
            return nil
        }
    }

    static func removal(_ entry: AndroidEntry) -> String {
        switch entry.kind {
        case .studio:
            "Move the app to the Trash. Its settings and caches in your Library stay until you remove them."
        case .systemImage,
             .platform,
             .buildTools,
             .sdkPart:
            "In Android Studio, Settings > Languages & Frameworks > Android SDK: uncheck it and apply. Projects that "
                + "need it download it again."
        case .emulator:
            "In Android Studio's Device Manager, choose Delete from the emulator's menu. Its apps and data go with it."
        case .gradleCache:
            [
                "It goes to the Trash, so you can put it back.",
                "\(entry.afterTrash.after)\(entry.afterTrash == .download ? ", so the next build is slower" : "").",
                entry.trashCaution,
            ]
            .compactMap(\.self)
            .joined(separator: " ")
        }
    }
}
