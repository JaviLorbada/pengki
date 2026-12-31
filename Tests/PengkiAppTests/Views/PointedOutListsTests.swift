import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// Each kind of part the biggest things open, while Pengki keeps none of its
/// item's folders, only the others, or all of them.
@MainActor
@Suite("The opened part on each list")
struct PointedOutListsTests {
    enum Kept: CaseIterable {
        case nothing
        case others
        case all
    }

    /// A part as it is opened, and what its line is called.
    struct Opening {
        var item = Item.derivedData
        let part: ItemPart
        /// Its folder, when it can be kept.
        var folder: String?
        /// Where the sizes are, or the paths.
        let line: String
        var keptLine = ""
        var list = PointedOut.List.parts
    }

    private let app = FakeApp().app()

    /// Two of each kind of folder, so a wrong line is there to be pointed out.
    private func result(_ opening: Opening, _ kept: Kept) -> ItemResult {
        let folders = switch opening.item {
        case .derivedData:
            ["Atlas", "Kite", "SourcePackages", "Tools", "CompilationCache.noindex", "ModuleCache.noindex"]
                .map { "/dd/\($0)" }
        case .cargoBuilds:
            ["/w/ferris/target", "/w/site/target"]
        default:
            ["/caches/mine", "/caches/org.swift.swiftpm"]
        }
        let isDerivedData = opening.item == .derivedData
        let sizes = Dictionary(uniqueKeysWithValues: folders.map { ($0, Int64(4096)) })
        return ItemResult(
            item: opening.item,
            paths: isDerivedData ? ["/dd"] : folders,
            kilobytes: Int64(folders.count) * 4096,
            location: "",
            derivedData: isDerivedData
                ? DerivedDataBreakdown(
                    compilationCacheKilobytes: 4096,
                    moduleCacheKilobytes: 4096,
                    otherKilobytes: 8192,
                    // An older scan didn't say what the rest has.
                    otherFolders: opening.part == .other ? nil : sizes.filter { folders[2...3].contains($0.key) },
                    projects: folders.prefix(2).map { folder in
                        let name = URL(fileURLWithPath: folder).lastPathComponent
                        return DerivedDataProject(
                            name: "\(name)/\(name)",
                            status: .gone,
                            kilobytes: 4096,
                            folder: folder,
                            workspacePath: "/w/\(name)",
                        )
                    },
                )
                : nil,
            folderKilobytes: opening.item == .cargoBuilds ? sizes : nil,
            kept: folders
                .filter { kept == .all || kept == .others && $0 != opening.folder }
                .map { KeptFolder(path: $0, repository: "\($0)/parser", kilobytes: 4096) },
        )
    }

    @Test(arguments: [
        Opening(part: .folder("/dd/Atlas"), folder: "/dd/Atlas", line: "Atlas", keptLine: "Atlas"),
        Opening(part: .folder("/dd/Tools"), folder: "/dd/Tools", line: "Other", keptLine: "Tools"),
        Opening(
            part: .compilationCache,
            folder: "/dd/CompilationCache.noindex",
            line: "Shared compilation cache",
            keptLine: "CompilationCache.noindex",
        ),
        Opening(
            part: .moduleCache,
            folder: "/dd/ModuleCache.noindex",
            line: "Shared module cache",
            keptLine: "ModuleCache.noindex",
        ),
        Opening(part: .other, line: "Other"),
        Opening(
            item: .cargoBuilds,
            part: .folder("/w/site/target"),
            folder: "/w/site/target",
            line: "site",
            keptLine: "site",
        ),
        Opening(
            item: .swiftpmCache,
            part: .folder("/caches/mine"),
            folder: "/caches/mine",
            line: "/caches/mine",
            keptLine: "mine",
            list: .paths,
        ),
    ], Kept.allCases)
    func `one line says it was opened, under Kept when it is kept`(opening: Opening, kept: Kept) throws {
        let result = self.result(opening, kept)
        self.app.showResults([result])
        self.app.biggestThings.onOpen?(.item(opening.item, opening.part))
        let texts = AccessibilityTree(ItemInspectorView().environment(models: self.app), width: 320, height: 1800).all
        let lines = texts.indices.filter { (texts[$0].label + texts[$0].value).contains("Opened from") }.map { index in
            // Where says it in a text of its own, under the path.
            texts[index].label.isEmpty ? texts[index - 1].value : texts[index].label
        }
        let isKept = kept == .all && opening.folder != nil

        #expect(lines == [isKept ? opening.keptLine : opening.line])
        let row = try #require(self.app.scan.tally.rows.first { $0.item == opening.item })
        #expect(self.app.overview.pointedOut(in: row)?.list == (isKept ? .kept : opening.list))
    }
}
