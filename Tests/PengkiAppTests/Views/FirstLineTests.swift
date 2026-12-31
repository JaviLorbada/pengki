import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The inspector's lists read along a name's first line: the check mark and
/// the size are where they are beside a short name, whatever the name's length.
@MainActor
@Suite("Check marks on a name's first line")
struct FirstLineTests {
    private let width: CGFloat = 264
    private let long = "customer-portal-next-generation-redesign-with-the-new-navigation-and-search"

    /// Each of the lists with one folder in it, by the folder's name.
    nonisolated static let lists: [(name: String, list: @MainActor @Sendable (String) -> AnyView)] = [
        ("Folders", { name in
            let path = "/w/\(name)/target"
            let result = ItemResult(
                item: .cargoBuilds,
                paths: [path],
                kilobytes: 9_000_000,
                location: "",
                folderKilobytes: [path: 9_000_000],
            )
            let list = PartsListView(result: result, color: .blue, pointedOut: nil, selectable: true)
            return AnyView(list.environment(models: Self.app(result)))
        }),
        ("Kept", { name in
            let path = "/w/\(name)/target"
            let kept = [KeptFolder(path: path, repository: path, kilobytes: 9_000_000)]
            let result = ItemResult(item: .cargoBuilds, paths: [], kilobytes: 0, location: "", kept: kept)
            return AnyView(KeptListView(item: .cargoBuilds, pointedOut: nil).environment(models: Self.app(result)))
        }),
        ("Not made by Xcode", { name in
            let folders = [UnrecognizedFolder(path: "/dd/\(name)", isRepository: false)]
            let result = ItemResult(item: .derivedData, paths: [], kilobytes: 0, location: "", unrecognized: folders)
            return AnyView(UnrecognizedListView(item: .derivedData).environment(models: Self.app(result)))
        }),
    ]

    private static func app(_ result: ItemResult) -> AppCoordinator {
        let app = FakeApp().app()
        app.showResults([result])
        return app
    }

    /// What is drawn between `columns`, from the top: where each thing starts
    /// and ends, in points.
    private func things(in list: some View, _ columns: Range<CGFloat>) throws -> [ClosedRange<CGFloat>] {
        let drawn = DrawnView(list.frame(maxHeight: .infinity, alignment: .top), width: self.width, height: 400)
        let image = try #require(NSBitmapImageRep(data: drawn.picture()))
        let scale = CGFloat(image.pixelsWide) / self.width
        let empty = image.colorAt(x: image.pixelsWide - 1, y: image.pixelsHigh - 1)
        let pixels = Int(columns.lowerBound * scale)..<Int(columns.upperBound * scale)
        return (0..<image.pixelsHigh)
            .split { y in pixels.allSatisfy { image.colorAt(x: $0, y: y) == empty } }
            .map { CGFloat($0.startIndex) / scale...CGFloat($0.endIndex) / scale }
    }

    /// The check mark: the tallest thing at the start of the lines.
    private func mark(in list: some View) throws -> ClosedRange<CGFloat> {
        let mark = try #require(self.things(in: list, 0..<16).max {
            $0.upperBound - $0.lowerBound < $1.upperBound - $1.lowerBound
        })
        try #require(mark.upperBound - mark.lowerBound > 12, "no check mark is drawn")
        return mark
    }

    @Test(arguments: lists)
    func `a long name leaves the check mark on its first line`(
        _ listed: (name: String, list: @MainActor @Sendable (String) -> AnyView),
    ) throws {
        #expect(try self.mark(in: listed.list(self.long)) == self.mark(in: listed.list("atlas")))
    }

    @Test(arguments: lists.prefix(2))
    func `a long name leaves the size on its first line`(
        _ listed: (name: String, list: @MainActor @Sendable (String) -> AnyView),
    ) throws {
        let size = { (name: String) in try #require(self.things(in: listed.list(name), 224..<264).first) }
        #expect(try size(self.long) == size("atlas"))
        let mark = try self.mark(in: listed.list(self.long))
        #expect(try abs(
            (size(self.long).lowerBound + size(self.long).upperBound) -
                (mark.lowerBound + mark.upperBound),
        ) <= 2)
    }

    @Test(arguments: [nil, "~/Movies/Walks"])
    func `a long name leaves a big thing's dot and size on its first line, and one line in the middle`(
        _ detail: String?,
    ) throws {
        let row = { (name: String, detail: String?) in
            BigThingRowView(
                thing: BigThing(
                    place: .item(.cargoBuilds, .folder("/w/\(name)/target")),
                    name: name,
                    detail: detail,
                    kilobytes: 9_000_000,
                    freedKilobytes: 9_000_000,
                    lastUse: "used today",
                    recency: .recent,
                    status: .neutral,
                ),
                fraction: 1,
                isSelected: false,
                select: {},
            )
            .environment(\.extrasColumns, ExtrasColumns(width: self.width))
        }
        let first = { (name: String, detail: String?, columns: Range<CGFloat>) in
            try #require(self.things(in: row(name, detail), columns).first)
        }
        let middle = { (range: ClosedRange<CGFloat>) in (range.lowerBound + range.upperBound) / 2 }
        let dot = { (name: String) in try middle(first(name, detail, 14..<22)) }
        #expect(try dot("atlas") == 20, "the middle of a row of 40 points")
        #expect(try first("atlas", detail, 34..<60) == first("atlas", nil, 34..<60), "the name stays where it is")
        #expect(try abs(dot(self.long) - middle(first(self.long, detail, 34..<150))) <= 2)
        #expect(try abs(dot(self.long) - middle(first(self.long, detail, 200..<250))) <= 1)
    }
}
