import CoreGraphics // swiftlint:disable:this unused_import - the file's only source of CGFloat
import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The part opened from the biggest things in every state of its item's row,
/// for each kind of item. What to expect is read from the inspector itself,
/// before anything is opened: whether a list of it has the folder.
@MainActor
@Suite("The opened part in every state of a row")
struct PointedOutStatesTests {
    /// A kind of item, and the folder opened of it.
    enum Kind: CaseIterable {
        case derivedData
        case customDerivedData
        case customDerivedDataRest
        case buildFolders
        case keptFolder
        /// As an older scan saved it, so Where lists it too.
        case keptFolderWithoutSizes
        case toolCaches
        case oneToolCache

        var opened: String {
            self == .customDerivedDataRest ? "/dd/SymbolCache.noindex" : "/dd/Atlas"
        }

        /// What its line is called where its size is.
        var name: String {
            switch self {
            case .customDerivedDataRest:
                "Other"
            case .buildFolders,
                 .keptFolder,
                 .keptFolderWithoutSizes:
                "dd"
            default:
                "Atlas"
            }
        }

        var result: ItemResult {
            let folders = ["/dd/Atlas", "/dd/SymbolCache.noindex"]
            let inside = DerivedDataBreakdown(
                otherKilobytes: 2,
                otherFolders: ["/dd/SymbolCache.noindex": 2],
                projects: [DerivedDataProject(
                    name: "Atlas/Atlas",
                    status: .gone,
                    kilobytes: 4,
                    folder: "/dd/Atlas",
                    workspacePath: "/w/Atlas",
                )],
            )
            return switch self {
            case .derivedData:
                ItemResult(item: .derivedData, paths: ["/dd"], kilobytes: 6, location: "", derivedData: inside)
            case .customDerivedData,
                 .customDerivedDataRest:
                ItemResult(item: .derivedData, paths: folders, kilobytes: 6, location: "", derivedData: inside)
            case .buildFolders:
                ItemResult(
                    item: .cargoBuilds,
                    paths: ["/dd/Atlas", "/w/kite/target"],
                    kilobytes: 6,
                    location: "",
                    folderKilobytes: ["/dd/Atlas": 4, "/w/kite/target": 2],
                )
            case .keptFolder,
                 .keptFolderWithoutSizes:
                ItemResult(
                    item: .cargoBuilds,
                    paths: ["/dd/Atlas", "/w/kite/target"],
                    kilobytes: 6,
                    location: "",
                    folderKilobytes: self == .keptFolder ? ["/dd/Atlas": 4, "/w/kite/target": 2] : nil,
                    kept: [KeptFolder(path: "/dd/Atlas", repository: "/dd/Atlas", kilobytes: 4)],
                )
            case .toolCaches:
                ItemResult(item: .toolCaches, paths: folders, kilobytes: 6, location: "")
            case .oneToolCache:
                ItemResult(item: .toolCaches, paths: ["/dd/Atlas"], kilobytes: 6, location: "")
            }
        }
    }

    private let app = FakeApp().app()

    /// Every text of the inspector of `row`, with its value.
    private func inspector(_ row: ScanRow) -> [(label: String, value: String)] {
        let scan = FakeScanResults()
        scan.tally = Tally(ordered: [row])
        let kept = KeptFoldersViewModel(
            scan: scan,
            marks: FakeMarking(),
        )
        let view = ItemDetailsView(row: row).environment(kept).environment(models: self.app)
        return AccessibilityTree(view, width: 320, height: 1000).all.map { ($0.label, $0.value) }
    }

    @Test(arguments: Kind.allCases, [
        ScanRow.State.waiting, .measuring, .measured, .cleaning, .cleaned, .notMeasured,
    ])
    func `it is pointed out once where a list has it, and nowhere else`(kind: Kind, state: ScanRow.State) {
        let result = kind.result
        let isThisScans = [.measured, .cleaning, .cleaned].contains(state)
        var row = ScanRow(item: result.item, state: state, result: isThisScans ? result : nil)
        row.previous = isThisScans ? nil : result

        let before = self.inspector(row)
        self.app.biggestThings.onOpen?(.item(result.item, .folder(kind.opened)))
        let after = self.inspector(row)

        // The only path is listed for being the one opened.
        let isListed = kind == .oneToolCache || before.contains { text in
            text.label == kind.name || text.label == kind.opened || text.value == kind.opened
        }
        let pointedOut = after.count { ($0.label + $0.value).contains("Opened from") }
        #expect(isListed || !isThisScans, "every kind is listed once measured")
        #expect(pointedOut == (isListed && state != .cleaned ? 1 : 0))

        // Opening it lists nothing else.
        func paths(_ texts: [(label: String, value: String)]) -> Int {
            texts.count { $0.label.hasPrefix("/") || $0.value.hasPrefix("/") }
        }
        #expect(paths(after) - paths(before) == (kind == .oneToolCache ? pointedOut : 0))
    }
}
