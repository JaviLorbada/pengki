import CoreGraphics // swiftlint:disable:this unused_import - the file's only source of CGFloat

/// The window's column sizes, shared by the views and the layout tests.
///
/// Every screen and inspector has to fit these minimums. Content that asks for
/// more than its column has makes AppKit's split view grow past the window or
/// collapse a column mid-layout, which is how the Xcode versions screen
/// crashed and the runtimes screen went blank.
enum WindowLayout {
    struct Range {
        let min: CGFloat
        let ideal: CGFloat
        let max: CGFloat
    }

    /// At its ideal every name fits on a line beside a size up to 99.9 GB, also
    /// while its row is chosen, which makes it bolder. With less room a long
    /// name takes two lines.
    static let sidebar = Range(min: 210, ideal: 248, max: 300)
    /// The inspector is a fixed column at the right of the detail area.
    static let inspectorWidth: CGFloat = 300
    /// The center column never gets narrower than this; screens must fit it.
    /// The header needs the most: the status's first sentence beside every
    /// control.
    static let centerMinimumWidth: CGFloat = 450
    /// How wide a screen's cards are in a center column of `width`: all of it
    /// but the 22 points each screen leaves on either side.
    static func cardWidth(forCenterWidth width: CGFloat) -> CGFloat { width - 44 }

    /// The lowest the window goes; columns must not ask for more height.
    static let minimumHeight: CGFloat = 560
    /// Room for the split view's dividers.
    static let dividers: CGFloat = 10
    /// The space around and between the rounded panels the columns sit in.
    static let gap: CGFloat = 8
    /// The sidebar's corner radius, which is concentric with the window's
    /// 26-point corner at the 8-point gap. The panels use it wherever they
    /// don't meet a window corner.
    static let panelCornerRadius: CGFloat = 18

    /// While the sidebar is hidden, the window's traffic lights and the
    /// sidebar's toggle sit over the center header's leading corner, with no
    /// title bar strip above it. The toggle, a plain icon there, ends 124
    /// points from the window's edge, measured in a debug window; the
    /// header's title and status start 16 points after it.
    static let windowControlsEnd: CGFloat = 124 + 16
    /// The room between a panel's top or bottom edge and the glass controls
    /// along it: the center header's row, the docked inspector's toggle and
    /// the overview's footer. The header's row used to be centered on the
    /// traffic lights' line, 26 points below the window's top, which left its
    /// controls, then 32 points tall, 2 to 4 points under the panel's edge while text sits
    /// 18 to 22 in from the sides. AppKit keeps the traffic lights where they
    /// are, so they stay on their own line in the sidebar's corner.
    static let controlInset: CGFloat = 16
    /// The panels' top row. Its controls are 28 points tall, centered in it.
    static let topRowHeight: CGFloat = 32
    /// The line the panels' top rows are centered on, from a panel's top
    /// edge: the center's title and controls, and the docked inspector's
    /// first line and toggle.
    static let topRowLine = controlInset + topRowHeight / 2
    /// The center header, with its top row in the middle: the title and status
    /// have as much room under them as over them. At 50 points, 2 under the
    /// row, the status nearly touched the header's line.
    static let headerHeight = topRowLine * 2
    /// The space above an inspector's first line, its eyebrow, which puts that
    /// line on the top row's line beside the inspector's toggle while the
    /// inspector is docked: the eyebrow's line is about 13 points.
    static let inspectorTopPadding: CGFloat = topRowLine - 13 / 2

    /// The window never gets narrower than the sidebar and the center at
    /// their minimums, so nothing is ever clipped.
    static let minimumWidth = sidebar.min + dividers + gap + centerMinimumWidth + gap

    /// The widest the sidebar may be in a window `width` points wide: what
    /// the center at its minimum leaves, between the sidebar's own limits.
    /// The sidebar sits a gap in from the window's edge, and the center a gap
    /// from each side of it. A sidebar dragged wide in a wide window gives way
    /// as the window narrows; AppKit kept it, and the split view grew past
    /// the window, cutting off the sidebar's leading edge and the center's
    /// trailing one.
    static func sidebarMaximum(forWindowWidth width: CGFloat) -> CGFloat {
        min(self.sidebar.max, max(self.sidebar.min, width - (self.gap + self.gap + self.centerMinimumWidth + self.gap)))
    }

    /// The narrowest the sidebar may be in a window `width` points wide: its
    /// ideal, so no name is cut, until the window has no room for that. A
    /// Mac keeps the width the sidebar had, from before the names needed more.
    static func sidebarMinimum(forWindowWidth width: CGFloat) -> CGFloat {
        min(self.sidebar.ideal, self.sidebarMaximum(forWindowWidth: width))
    }

    /// The detail area holds the center at its minimum and the inspector,
    /// each in its panel.
    static let detailWidthWithInspector = gap + centerMinimumWidth + gap + inspectorWidth + gap
    /// The inspector stops sitting beside the center and floats over it when
    /// the detail area gets narrower than this, before the center would have
    /// to go below its minimum; it docks again from `inspectorShowFrom`, a
    /// little wider, so it doesn't flicker at the edge. With the sidebar at
    /// its usual width that is about 1000 points of window.
    static let inspectorHideBelow = detailWidthWithInspector + 20
    static let inspectorShowFrom = detailWidthWithInspector + 40
}
