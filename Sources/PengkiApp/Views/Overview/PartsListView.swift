import PengkiKit
import SwiftUI

extension ItemPart {
    /// What the inspector's list calls it: a project, or a build folder, by
    /// the folder it belongs to.
    func listName(in result: ItemResult) -> String {
        switch self {
        case .compilationCache:
            "Shared compilation cache"
        case .moduleCache:
            "Shared module cache"
        case .other:
            "Other"
        case let .folder(path):
            result.derivedData?.projects.first { $0.folder == path }.map(DerivedDataParts.displayName)
                ?? result.worktrees?[path].map { WorktreeBuildName(folder: path, worktree: $0).text }
                ?? URL(fileURLWithPath: path).deletingLastPathComponent().lastPathComponent
        }
    }

    /// What a sentence calls it, clear out of context: "DerivedData for
    /// Atlas", "the compilation cache", "the SwiftPM cache", "kite-1/.build".
    func sentenceName(in result: ItemResult) -> String {
        switch self {
        case .compilationCache:
            "the compilation cache"
        case .moduleCache:
            "the module cache"
        case .other:
            "the rest of DerivedData"
        case .folder where result.derivedData != nil:
            "DerivedData for \(self.listName(in: result))"
        case .folder where result.isOnePackageCache:
            "the \(result.item.questionName(leads: false))"
        case let .folder(path):
            "\(self.listName(in: result))/\(URL(fileURLWithPath: path).lastPathComponent)"
        }
    }
}

/// How the inspector names DerivedData's projects.
enum DerivedDataParts {
    /// The folder the project lives in, "atlas-2" for `.../atlas-2/Atlas.xcodeproj`:
    /// what tells apart copies of one project, and what you see in Finder.
    /// The project's own name when it sits at the top of the disk.
    nonisolated static func displayName(_ project: DerivedDataProject) -> String {
        guard let slash = project.name.lastIndex(of: "/") else {
            return project.name
        }

        let folder = project.name[..<slash]
        return folder.isEmpty ? String(project.name[project.name.index(after: slash)...]) : String(folder)
    }
}

/// An item's parts, largest first, each with a box to clean it on its own:
/// DerivedData's shared caches, projects with their last build, and the
/// rest; or a build item's folders, by the project each belongs to. Not the
/// kept ones, which `KeptListView` shows. Past the five largest projects or
/// folders, the rest open to show each. The one opened from the biggest things
/// always shows, and so do the folders that don't count, which say why.
struct PartsListView: View {
    @Environment(OverviewViewModel.self) private var overview
    @Environment(ScanModel.self) private var scan
    @Environment(MarksModel.self) private var marks
    @Environment(CleaningModel.self) private var cleaning
    let result: ItemResult
    let color: Color
    let pointedOut: PointedOut?
    /// Whether parts can be ticked: this scan's result, not the last one's.
    var selectable = false
    /// Whether every project or folder shows, rather than the five largest
    /// and the rest summed.
    @State private var showsAll = false

    static let shown = 5

    /// Whether the inspector lists the item's parts.
    nonisolated static func lists(_ result: ItemResult) -> Bool {
        result.derivedData != nil || self.listsFolders(result)
    }

    /// Whether it lists a build item's folders, which the scan measured one by one.
    nonisolated static func listsFolders(_ result: ItemResult) -> Bool {
        result.item.cleansByFolder && result.folderKilobytes != nil
    }

    struct Line: Identifiable {
        let id: String
        let name: String
        var status = ""
        /// How recently its status says it was used, for how it shows.
        var recency: Recency?
        /// A second line, the folder's path, for a build item's folder.
        var detail: String?
        let kilobytes: Int64
        var help = ""
        /// What ticking it cleans; nil for the ones summed in one line.
        var part: ItemPart?

        /// Whether it just changed or holds an archive, so its size counts nowhere.
        var isUncounted = false
    }

    private var isDerivedData: Bool {
        self.result.derivedData != nil
    }

    var lines: [Line] {
        if let breakdown = result.derivedData {
            return self.lines(breakdown)
        }
        // Any other item shows here only what a clean took of it, to put back.
        guard Self.listsFolders(self.result) else {
            return []
        }

        let folders = self.result
            .listedPaths
            .filter { !self.result.keeps(.folder($0)) || self.result.isUncounted(.folder($0)) }
            .map { (path: $0, kilobytes: self.result.kilobytes(of: .folder($0))) }
            .sorted { $0.kilobytes > $1.kilobytes }
        let names = Self.folderNames(self.result.listedPaths, worktrees: self.result.worktrees)
        let first = FirstRows(folders, limit: self.showsAll ? nil : Self.shown) {
            self.isOpened(.folder($0.path)) || self.result.isUncounted(.folder($0.path))
        }
        var lines = first.shown.map { folder in
            let lastUse = self.overview.lastUse(of: .folder(folder.path), in: self.result)
            return Line(
                id: folder.path,
                name: names[folder.path] ?? folder.path,
                status: lastUse.text ?? "",
                recency: lastUse.recency,
                detail: self.scan.tilde(folder.path),
                kilobytes: folder.kilobytes,
                help: self.scan.tilde(folder.path),
                part: .folder(folder.path),
                isUncounted: self.result.isUncounted(.folder(folder.path)),
            )
        }
        let rest = first.rest
        if !rest.isEmpty {
            lines.append(Line(
                id: "rest",
                name: rest.count == 1 ? "1 more folder" : "\(rest.count) more folders",
                kilobytes: rest.reduce(0) { $0 + $1.kilobytes },
            ))
        }
        return lines
    }

    private func lines(_ breakdown: DerivedDataBreakdown) -> [Line] {
        var lines: [Line] = []
        for part in [ItemPart.compilationCache, .moduleCache, .other] where breakdown.kilobytes(of: part) > 0 {
            lines.append(Line(
                id: part.listName(in: self.result),
                name: part.listName(in: self.result),
                kilobytes: breakdown.kilobytes(of: part),
                part: part,
            ))
        }
        let projects = breakdown.projects.filter { !self.result.keeps(.folder($0.folder)) }
        let first = FirstRows(projects, limit: self.showsAll ? nil : Self.shown) {
            self.isOpened(.folder($0.folder))
        }
        for project in first.shown {
            let lastUse = self.overview.lastUse(of: .folder(project.folder), in: self.result)
            lines.append(Line(
                id: project.folder,
                name: DerivedDataParts.displayName(project),
                status: lastUse.text ?? "",
                recency: lastUse.recency,
                kilobytes: project.kilobytes,
                help: self.scan.tilde(project.workspacePath),
                part: .folder(project.folder),
            ))
        }
        let rest = first.rest
        if !rest.isEmpty {
            lines.append(Line(
                id: "rest",
                name: rest.count == 1 ? "1 more project" : "\(rest.count) more projects",
                kilobytes: rest.reduce(0) { $0 + $1.kilobytes },
            ))
        }
        return Self.ordered(lines)
    }

    /// Room for a checkbox and the space after it, which the bars start past.
    private static let checkboxWidth: CGFloat = 24

    var body: some View {
        let lines = lines
        let largest = Double(max(lines.map(\.kilobytes).max() ?? 1, 1))
        let partsClean = self.cleaning.toldPartsClean(of: self.result.item)
        // Nothing to list when every folder was kept, until one is cleaned.
        if !lines.isEmpty || partsClean != nil {
            self.list(lines, largest: largest, partsClean: partsClean)
        }
    }

    private func list(_ lines: [Line], largest: Double, partsClean: PartsClean?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            EyebrowView(text: self.isDerivedData ? "Inside" : "Folders", isHeading: true)
            if let partsClean {
                LastPartsCleanView(partsClean: partsClean)
            }
            ForEach(lines) { line in
                self.line(line, largest: largest)
            }
            if self.showsAll {
                Button(self.isDerivedData ? "Show fewer projects" : "Show fewer folders") {
                    self.toggleAll()
                }
                .buttonStyle(.link)
                .font(.caption2)
            }
            ForEach(UncountedNotes(self.result).texts, id: \.self) { note in
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if self.isDerivedData {
                Text("Each part comes back as you build; projects you no longer build stay gone.")
                    .font(.caption)
                    .foregroundStyle(.muted)
            }
        }
    }

    private func line(_ line: Line, largest: Double) -> some View {
        let indent = self.selectable ? Self.checkboxWidth : 0
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstLine, spacing: 8) {
                if self.selectable {
                    self.checkbox(line)
                }
                if line.part == nil {
                    self.showAll(line)
                } else {
                    WholeNameView(name: line.name)
                        .help(line.help)
                }
                Spacer(minLength: 4)
                Text(SizeText.of(kilobytes: line.kilobytes))
                    .fontWeight(.semibold)
                    .monospacedDigit()
                    .foregroundStyle(line.isUncounted ? AnyShapeStyle(.muted) : AnyShapeStyle(.primary))
                    .frame(width: 60, alignment: .trailing)
            }
            .font(.callout)
            // Under the name, as on the Overview's rows: when it was last
            // used, then a folder's path, beside it when the whole path fits
            // on one line, under it otherwise.
            if !line.status.isEmpty || line.detail != nil {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) {
                        self.caption(line)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        self.caption(line)
                    }
                }
                .padding(.leading, indent)
            }
            if let pointedOut, self.isOpened(line.part) {
                OpenedNoteView(pointedOut: pointedOut, item: self.result.item)
                    .padding(.leading, indent)
            }
            ThinBarView(
                fraction: Double(line.kilobytes) / largest,
                color: line.isUncounted ? StatusColor.neutral.color : self.color,
                height: 3,
            )
            .padding(.leading, indent)
        }
        .padding(.vertical, 4)
        .openedLine(self.isOpened(line.part))
        // A stop where the line does something: ticking its part, or opening
        // the line that sums the rest.
        .inspectorLine(self.spoken(line), isStop: self.selectable || line.part == nil) {
            if let part = line.part {
                self.marks.toggle(part, of: self.result.item)
            } else {
                self.toggleAll()
            }
        }
        // A project or a build folder: one folder, to reveal or copy.
        .contextMenu {
            if case let .folder(path) = line.part {
                FolderMenuView(path: path)
            }
        }
    }

    @ViewBuilder
    private func checkbox(_ line: Line) -> some View {
        if let part = line.part {
            let item = self.result.item
            Toggle("Mark \(line.name) for cleaning", isOn: Binding(
                get: { self.marks.markedParts(of: item).contains(part) },
                set: { self.marks.setMarked(part, of: item, $0) },
            ))
            .toggleStyle(.checkbox)
            .labelsHidden()
            .disabled(!self.marks.canTickParts)
            // The line is the stop, so the box isn't a second one.
            .focusable(false)
            .frame(width: Self.checkboxWidth - 8, alignment: .leading)
        } else {
            Color.clear.frame(width: Self.checkboxWidth - 8)
        }
    }

    /// "7 more projects ›", which opens to show each.
    private func showAll(_ line: Line) -> some View {
        Button {
            self.toggleAll()
        } label: {
            HStack(spacing: 4) {
                Text(line.name).lineLimit(1)
                Image(systemName: "chevron.right").font(.caption2.weight(.semibold)).foregroundStyle(.muted)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // The line is the stop, so the button isn't a second one.
        .focusable(false)
        .help(
            self.isDerivedData
                ? "Show each project, to clean it on its own"
                : "Show each folder, to clean it on its own",
        )
    }

    private func toggleAll() {
        withAnimation(Motion.animation(.easeInOut(duration: 0.25))) { self.showsAll.toggle() }
    }
}

extension PartsListView {
    /// Largest first, with the summed line, which opens to show the rest,
    /// last, where "Show fewer" takes its place once open.
    static func ordered(_ lines: [Line]) -> [Line] {
        let parts = lines.filter { $0.part != nil }.sorted { $0.kilobytes > $1.kilobytes }
        return parts + lines.filter { $0.part == nil }
    }

    /// Each folder by the folder it sits in, "kite-1" for
    /// `.../kite-1/.build`, and by the two above it where that name repeats.
    /// One among `worktrees` goes by its git worktree.
    nonisolated static func folderNames(_ paths: [String], worktrees: [String: String]?) -> [String: String] {
        func parents(_ path: String, _ count: Int) -> String {
            path.split(separator: "/").dropLast().suffix(count).joined(separator: "/")
        }
        var names = Dictionary(uniqueKeysWithValues: paths.map { path in
            (path, worktrees?[path].map { WorktreeBuildName(folder: path, worktree: $0).text } ?? parents(path, 1))
        })
        let repeated = Dictionary(grouping: names.values) { $0 }.filter { $0.value.count > 1 }
        for path in paths where repeated[names[path] ?? ""] != nil {
            names[path] = parents(path, 2)
        }
        return names
    }
}

extension PartsListView {
    /// Whether it is the part opened from the biggest things.
    private func isOpened(_ part: ItemPart?) -> Bool {
        self.pointedOut?.isLine(part, of: .parts) ?? false
    }

    /// When a part was last used, and a folder's whole path, on as many
    /// lines as it takes.
    @ViewBuilder
    private func caption(_ line: Line) -> some View {
        if !line.status.isEmpty {
            let status = StatusColor(lastUse: line.recency)
            BadgeView(text: line.status, status: status)
                // A badge fills its line, so it needs more room than words.
                .padding(.vertical, status.hasBadge ? 2 : 0)
        }
        if let detail = line.detail {
            Text(detail)
                .font(.caption2.monospaced())
                .foregroundStyle(.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// "kite-1", "26 MB, used 3 weeks ago, ~/w/kite-1/.build, not marked", and
    /// before the mark where it was opened from; marks only on a line that
    /// can be ticked.
    private func spoken(_ line: Line) -> SpokenLine {
        let marked = line.part.map { self.marks.markedParts(of: self.result.item).contains($0) }
        return SpokenLine(
            name: line.name,
            size: SizeText.of(kilobytes: line.kilobytes),
            details: [
                line.status,
                line.detail,
                self.isOpened(line.part) ? self.pointedOut?.note : nil,
            ],
            marked: self.selectable ? marked : nil,
        )
    }
}
