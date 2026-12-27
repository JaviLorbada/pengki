import SwiftUI
import Testing
@testable import PengkiApp

@MainActor
@Suite("Sidebar")
struct SidebarViewTests {
    /// Every row says the same, so its letters start at the same place in
    /// each. A macOS that moves what is inside a group by another amount
    /// fails here first.
    @Test(arguments: [SidebarRowSize.small, .medium, .large])
    func `every kind of row starts its name in one column`(_ size: SidebarRowSize) async throws {
        let list = List(selection: .constant(Screen?.none)) {
            SidebarRowView(title: "HHH", kilobytes: nil, color: .clear)
            // As wide as it is, and not drawn: only the names are looked for.
            Label {
                Text("HHH")
            } icon: {
                Image(systemName: "shippingbox").hidden()
            }
            DisclosureGroup(isExpanded: .constant(true)) {
                SidebarRowView(title: "HHH", kilobytes: nil).tag(Screen.worktrees)
            } label: {
                Label {
                    Text("HHH")
                } icon: {
                    Color.clear.frame(width: 8, height: 8)
                }
            }
        }
        .listStyle(.sidebar)
        .environment(\.sidebarRowSize, size)
        let drawn = DrawnView(list, width: 248, height: 200)
        // The list puts what is inside a group in its place on its second pass.
        _ = drawn.picture()
        await Task.yield()
        let starts = try self.starts(in: drawn)
        #expect(starts.count == 4)
        #expect(Set(starts).count == 1, "they start at \(starts)")
    }

    /// Where the four names start, in pixels, looking past the group's arrow.
    private func starts(in drawn: DrawnView) throws -> [Int] {
        let image = try #require(NSBitmapImageRep(data: drawn.picture()))
        let scale = CGFloat(image.pixelsWide) / image.size.width
        let columns = Int(30 * scale)..<Int(120 * scale)
        let firsts = (0..<image.pixelsHigh).map { y in
            let background = image.colorAt(x: columns.lowerBound, y: y)?.brightnessComponent ?? 0
            return columns.first { x in
                abs((image.colorAt(x: x, y: y)?.brightnessComponent ?? 0) - background) > 0.2
            }
        }
        return firsts.split(separator: nil).compactMap { $0.compactMap(\.self).min() }
    }
}
