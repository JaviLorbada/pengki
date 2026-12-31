import PengkiKit
import Testing
@testable import PengkiApp

@Suite("Runtime copy")
struct RuntimeCopyTests {
    private func runtime(daysAgo: Int?, simulators: Int) -> SimulatorRuntime {
        SimulatorRuntime(
            id: "A",
            identifier: "com.apple.CoreSimulator.SimRuntime.iOS-18-5",
            platform: "iOS",
            version: "18.5",
            build: "22F77",
            kilobytes: 8_007_813,
            lastUsedDay: daysAgo.map { _ in "2026-03-01" },
            daysSinceUsed: daysAgo,
            simulatorCount: simulators,
        )
    }

    @Test
    func `a flagged runtime's badge says for how long it has gone unused, and that no simulator uses it`() {
        #expect(self.runtime(daysAgo: 235, simulators: 2).badge(staleDays: 90) == "235 days unused")
        #expect(self.runtime(daysAgo: 235, simulators: 0).badge(staleDays: 90) == "235 days unused, no simulators")
        #expect(self.runtime(daysAgo: 3, simulators: 0).badge(staleDays: 90) == "no simulators")
        #expect(self.runtime(daysAgo: nil, simulators: 0).badge(staleDays: 90) == "no simulators")
    }

    @Test
    func `removing one is the main button, since Xcode downloads it again`() {
        let action = self.runtime(daysAgo: 3, simulators: 2).removalAction
        #expect(action == QuestionAction(title: "Remove Runtime", outcome: .canComeBack))
    }

    @Test(arguments: [nil, 0, 89, 90, 235] as [Int?])
    func `it has a badge exactly when the kit flags it`(daysAgo: Int?) {
        for simulators in [0, 1, 2] {
            let runtime = self.runtime(daysAgo: daysAgo, simulators: simulators)
            #expect((runtime.badge(staleDays: 90) != nil) == (runtime.flagReason(staleDays: 90) != nil))
        }
    }
}
