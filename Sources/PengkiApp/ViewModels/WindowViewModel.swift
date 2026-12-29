import CoreGraphics // swiftlint:disable:this unused_import - the file's only source of CGFloat
import Observation
import PengkiKit

/// The screens the sidebar lists, one on show at a time.
enum Screen: Hashable {
    case overview
    /// What was cleaned in the last days.
    case cleaned
    /// The overview with only one cache's items.
    case cache(Family)
    case xcodeVersions
    case simulatorRuntimes
    case simulators
    case androidStudios
    case androidSDK
    case gradleCaches
    case worktrees
    /// The biggest single things of every other screen.
    case biggestThings
    /// A coding agent or AI tool, by the name the kit gives it.
    case agentTool(String)

    /// The cache whose items the overview lists; nil when it lists them all.
    var family: Family? {
        if case let .cache(family) = self {
            family
        } else {
            nil
        }
    }

    /// The overview, whole or of one cache.
    var isOverview: Bool {
        self == .overview || self.family != nil
    }

    /// Whether it lists things the inspector says more about.
    var hasInspector: Bool {
        self != .cleaned
    }
}

/// The window's own state: the screen on show, Ring or Blocks, whether and
/// where the inspector shows, the sheet that lists a notice in full, and
/// the window asked to open from outside it.
@MainActor
@Observable
final class WindowViewModel: Navigation {
    enum ChartStyle: String, CaseIterable, Identifiable {
        case ring = "Ring"
        case blocks = "Blocks"
        var id: Self {
            self
        }
    }

    /// Where the inspector shows.
    enum InspectorPlacement: String {
        /// In its own panel beside the center, when the window has room.
        case docked
        /// Over the center's trailing side, when the window is too narrow
        /// for it beside the center: still there to read, and to hide.
        case floating
        case hidden
    }

    /// The sidebar's selection.
    var screen: Screen = .overview
    /// The overview's chart, picked in its header.
    var chartStyle: ChartStyle = .ring
    /// The notice whose whole list a sheet shows, after its alert's Show
    /// All; closing the sheet clears it.
    var listedNotice: CleanNotice?
    /// Whether you want the inspector. It shows whenever you do, beside the
    /// center or over it (`inspectorPlacement`), on a screen that has one.
    private(set) var wantsInspector = true
    /// Whether the detail area has room for the inspector beside the center
    /// at its minimum: `detailWidthChanged(_:)` keeps it.
    private(set) var inspectorHasRoom = true
    /// The height of the overview's footer, which a floating inspector stays
    /// above so the footer's buttons stay in reach.
    private(set) var overviewFooterHeight: CGFloat = 0
    /// How many times something outside the window asked for it, as an App
    /// Intent does. The window's scene opens the window each time: it is
    /// there while the window is closed, when no view may be.
    private(set) var openRequests = 0

    var inspectorPlacement: InspectorPlacement {
        guard self.wantsInspector, self.screen.hasInspector else {
            return .hidden
        }

        return self.inspectorHasRoom ? .docked : .floating
    }

    var inspectorShown: Bool {
        self.inspectorPlacement != .hidden
    }

    /// Lists every line of `notice` in a sheet, once its alert has had a
    /// moment to close, as a clean waits before its next alert.
    func showAll(_ notice: CleanNotice) {
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            self.listedNotice = notice
        }
    }

    /// What the inspector's toggle and the View menu do: show or hide it. In
    /// a window too narrow for it beside the center, it floats over it; the
    /// window keeps its size.
    func toggleInspector() {
        self.wantsInspector.toggle()
    }

    /// The detail area is now `width` wide. The inspector floats over the
    /// center once the area can't hold the center at its minimum beside it,
    /// and docks again only with some room to spare, so it doesn't flicker
    /// at the edge. The area's width doesn't depend on where the inspector
    /// is, so this can't feed back on itself.
    func detailWidthChanged(_ width: CGFloat) {
        let hasRoom = self.inspectorHasRoom
            ? width >= WindowLayout.inspectorHideBelow
            : width >= WindowLayout.inspectorShowFrom
        if hasRoom != self.inspectorHasRoom {
            self.inspectorHasRoom = hasRoom
        }
    }

    /// The overview measured its footer.
    func overviewFooterMeasured(_ height: CGFloat) {
        self.overviewFooterHeight = height
    }

    /// Shows `screen`, as the sidebar does.
    func show(_ screen: Screen) {
        self.screen = screen
    }

    /// Shows `screen` and asks for the window, open or closed, for what runs
    /// outside any view.
    func open(_ screen: Screen) {
        self.show(screen)
        self.openRequests += 1
    }

    /// Shows the overview with `style`, as the View menu's Ring and Blocks do;
    /// the cache it shows stays.
    func showChart(_ style: ChartStyle) {
        if !self.screen.isOverview {
            self.show(.overview)
        }
        self.chartStyle = style
    }
}
