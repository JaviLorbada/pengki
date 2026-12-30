import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

/// The names in the inspector's lists, whole however long.
@MainActor
@Suite("Long names in the inspector")
struct InspectorNamesTests {
    /// How tall DerivedData's list is with one project in it.
    private func height(project: String) -> CGFloat {
        let app = FakeApp().app()
        let result = ItemResult(
            item: .derivedData,
            paths: ["/dd"],
            kilobytes: 9,
            location: "/dd",
            derivedData: DerivedDataBreakdown(projects: [DerivedDataProject(
                name: "\(project)/App.xcodeproj",
                status: .gone,
                kilobytes: 9,
                folder: "/dd/App",
                workspacePath: "/w/App.xcodeproj",
            )]),
        )
        app.showResults([result])
        let list = PartsListView(result: result, color: .blue, pointedOut: nil, selectable: true)
        return NSHostingController(rootView: list.environment(models: app))
            .sizeThatFits(in: CGSize(width: 264, height: 10000))
            .height
    }

    @Test
    func `a project with a long name takes the lines its name needs`() {
        let line = self.height(project: "atlas")
        #expect(self.height(project: "customer-portal-next-generation-redesign") >= line + 14)
        #expect(self.height(project: "atlas-2") == line)
    }
}
