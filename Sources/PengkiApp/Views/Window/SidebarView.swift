import PengkiKit
import SwiftUI

struct SidebarView: View {
    @Environment(WindowViewModel.self) private var window
    @Environment(ScanModel.self) private var scan
    @State private var showsXcode = true // swiftlint:disable:this unused_declaration - used as $showsXcode
    @State private var showsAndroid = true // swiftlint:disable:this unused_declaration - used as $showsAndroid
    @State private var showsGit = true // swiftlint:disable:this unused_declaration - used as $showsGit
    @State private var showsAgents = true // swiftlint:disable:this unused_declaration - used as $showsAgents
    /// Whether rows reach under the disk meter, scrolled there or by default.
    @State private var hasRowsUnderMeter = false

    private func row(
        _ title: String,
        kilobytes: Int64?,
        screen: Screen,
        showsZero: Bool = true,
    ) -> some View {
        SidebarRowView(title: title, kilobytes: kilobytes, showsZero: showsZero)
            .tag(screen)
            .accessibilityElement(children: .combine)
    }

    var body: some View {
        @Bindable var window = self.window
        List(selection: $window.screen.optional) {
            Label("Overview", systemImage: "chart.pie")
                .tag(Screen.overview)
            Label(Screen.cleaned.title, systemImage: "chart.bar")
                .tag(Screen.cleaned)

            Section("Caches") {
                ForEach(Family.allCases) { family in
                    SidebarRowView(
                        title: family.name,
                        kilobytes: self.scan.tally.measuredKilobytes(of: family),
                        color: Palette.color(family),
                        isPrevious: self.scan.tally.familyShowsPrevious(family),
                    )
                    .tag(Screen.cache(family))
                    .accessibilityElement(children: .combine)
                }
            }

            // Listed, never cleaned: each tool's group under its own heading.
            Section("Also worth a look") {
                // No size: one thing can be inside another, so a sum would lie.
                Label(Screen.biggestThings.title, systemImage: "shippingbox")
                    .tag(Screen.biggestThings)
                DisclosureGroup(isExpanded: self.$showsXcode) {
                    self.row("Versions", kilobytes: self.scan.extras?.xcodesKilobytes, screen: .xcodeVersions)
                    self.row(
                        "Simulator runtimes",
                        kilobytes: self.scan.extras?.runtimesKilobytes,
                        screen: .simulatorRuntimes,
                    )
                    self.row("Simulators", kilobytes: self.scan.extras?.simulatorsKilobytes, screen: .simulators)
                } label: {
                    Label("Xcode", systemImage: "hammer")
                }
                DisclosureGroup(isExpanded: self.$showsAndroid) {
                    self.row("Versions", kilobytes: self.scan.android?.studiosKilobytes, screen: .androidStudios)
                    self.row("SDK and emulators", kilobytes: self.scan.android?.sdkKilobytes, screen: .androidSDK)
                    self.row(
                        "Gradle caches",
                        kilobytes: self.scan.android?.gradleCachesKilobytes,
                        screen: .gradleCaches,
                    )
                } label: {
                    Label("Android Studio", systemImage: "iphone.gen3")
                }
                DisclosureGroup(isExpanded: self.$showsGit) {
                    // The help says how many have something to lose.
                    self.row(
                        "Worktrees",
                        kilobytes: self.scan.extras?.worktreesKilobytes,
                        screen: .worktrees,
                        showsZero: false,
                    )
                    .help(self.scan.extras.map { WorktreeWords.summary($0.worktrees) } ?? "Listing worktrees…")
                } label: {
                    Label("Git", systemImage: "arrow.triangle.branch")
                }
                // A row per tool found; none found, no group.
                if let tools = self.scan.agents, !tools.isEmpty {
                    DisclosureGroup(isExpanded: self.$showsAgents) {
                        ForEach(tools) { tool in
                            self.row(tool.name, kilobytes: tool.kilobytes, screen: .agentTool(tool.name))
                        }
                    } label: {
                        Label("Coding agents", systemImage: "sparkles")
                    }
                }
            }
        }
        .listStyle(.sidebar)
        // The meter is bare text, and only the hard style blurs the names
        // behind it past reading. With nothing there it still draws its line,
        // which scrollEdgeEffectHidden leaves; the automatic one draws none.
        .scrollEdgeEffectStyle(self.hasRowsUnderMeter ? .hard : .automatic, for: .bottom)
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentSize.height > geometry.bounds.maxY - geometry.contentInsets.bottom + 1
        } action: { _, isUnder in
            self.hasRowsUnderMeter = isUnder
        }
        .safeAreaBar(edge: .bottom) {
            // From the headers' leading edge to the sizes' trailing one.
            DiskMeterView()
                .padding(.top, 8)
                .padding(.leading, 14)
                .padding(.trailing, 16)
                .padding(.bottom, 16)
        }
    }
}

/// The boot volume: used, reclaimable, free.
struct DiskMeterView: View {
    @Environment(ScanModel.self) private var scan

    var body: some View {
        let space = self.scan.diskSpace
        let total = Double(max(space?.totalKilobytes ?? 1, 1))
        let free = Double(space?.freeKilobytes ?? 0)
        let reclaimable = min(Double(scan.tally.reclaimableKilobytes), max(total - free, 0))
        let usedOther = max(total - free - reclaimable, 0)

        VStack(alignment: .leading, spacing: 8) {
            // Beside the name while both fit whole, under it otherwise.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    self.volume
                    Spacer()
                    self.freeSpace
                }
                VStack(alignment: .leading, spacing: 2) {
                    self.volume
                    self.freeSpace
                }
            }
            GeometryReader { proxy in
                let width = proxy.size.width - 4
                HStack(spacing: 2) {
                    Rectangle().fill(.primary.opacity(0.22)).frame(width: width * usedOther / total)
                    Rectangle().fill(Palette.reclaimable).frame(width: width * reclaimable / total)
                    Rectangle().fill(.primary.opacity(0.07))
                }
                .clipShape(Capsule())
            }
            .frame(height: 6)
            .animation(Motion.animation(.easeInOut(duration: 0.4)), value: reclaimable)
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 2).fill(Palette.reclaimable).frame(width: 8, height: 8)
                Text("\(SizeText.of(kilobytes: self.scan.tally.reclaimableKilobytes)) reclaimable")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.muted)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var volume: some View {
        Text(self.scan.volumeName).font(.callout.weight(.semibold))
    }

    @ViewBuilder
    private var freeSpace: some View {
        if let space = self.scan.diskSpace {
            Text(space.freeOfTotal)
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.muted)
                .inPlaceAtOnce(as: space.freeOfTotal)
        }
    }
}

extension Screen {
    /// Lets a non-optional selection drive a List, which wants an optional one.
    var optional: Screen? {
        get { self }
        set {
            if let newValue {
                self = newValue
            }
        }
    }
}
