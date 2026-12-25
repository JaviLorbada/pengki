import Darwin
import Dispatch
import Synchronization
import Testing
@testable import PengkiKit

@Suite("Scan priority")
struct ScanPriorityTests {
    @Test(arguments: [
        (ScanOptions.daily, TaskPriority.utility, DispatchQoS.QoSClass.utility),
        (.interactive, .userInitiated, .userInitiated),
    ])
    func `a scan's git calls and the walk through the projects run at its own priority`(
        options: ScanOptions,
        priority: TaskPriority,
        quality: DispatchQoS.QoSClass,
    ) async throws {
        let mac = FakeMac()
        let project = "\(mac.home.projects)/Atlas"
        mac.home.mkdir("\(project)/.git")
        mac.home.touch("\(project)/Package.swift")
        mac.home.fill("\(project)/.build")
        let asked = Mutex<[TaskPriority]>([])
        mac.tools.gitAnswer = { _, _ in
            asked.withLock { $0.append(Task.currentPriority) }
            return ""
        }
        let walk = PriorityWalk()
        let engine = try Engine(
            config: ScanConfig.fromEnvironment(mac.home.environment),
            dependencies: Dependencies(tools: mac.tools.tools, walker: walk),
        )

        let events = await engine.scan(options).collected()

        #expect(events.result(.swiftpmBuilds)?.paths.count == 1)
        let priorities = asked.withLock { $0 }
        #expect(!priorities.isEmpty)
        #expect(priorities.allSatisfy { $0 == priority }, "\(priorities)")
        #expect(walk.qualities == [quality])
    }

    @Test(arguments: [
        (TaskPriority.utility, DispatchQoS.QoSClass.utility),
        (.medium, .userInitiated),
        (.userInitiated, .userInitiated),
    ])
    func `a folder is measured at a low priority only for a low priority task`(
        priority: TaskPriority,
        quality: DispatchQoS.QoSClass,
    ) async {
        let home = FakeHome()
        let folder = home.fill(home.path("Folder"))

        let measured = await self.run(at: priority) {
            let seen = Mutex<DispatchQoS.QoSClass?>(nil)
            _ = await SizeMeasurer().measureOffPool(folder) { _ in
                seen.withLock { $0 = DispatchQoS.QoSClass(rawValue: qos_class_self()) }
            }
            return seen.withLock { $0 }
        }

        #expect(measured == quality)
    }

    /// A thread's priority doesn't reach the tool it starts, so this asks the
    /// tool. macOS runs a process at 31 unless told otherwise, and at 20 at
    /// most at utility.
    @Test(arguments: [(TaskPriority.utility, true), (.userInitiated, false)])
    func `a tool, and what that tool starts, run at a low priority only for a low priority task`(
        priority: TaskPriority,
        isLow: Bool,
    ) async throws {
        let script = "ps -o pri= -p $$; /bin/sh -c 'ps -o pri= -p $$; true'; true"
        let output = await self.run(at: priority) {
            await LiveProcessRunner(environment: [:]).run("/bin/sh", ["-c", script])?.text
        }
        let priorities = try #require(output)
            .split(separator: "\n")
            .compactMap { Int($0.trimmingPrefix { $0 == " " }) }

        #expect(priorities.count == 2)
        #expect(priorities.allSatisfy { ($0 <= 20) == isLow }, "\(priorities)")
    }

    /// What `work` returns, run in a task at `priority`. Waiting for the
    /// task itself would raise its priority to the test's, so this waits for
    /// a continuation.
    private func run<Value: Sendable>(
        at priority: TaskPriority,
        _ work: @escaping @Sendable () async -> Value,
    ) async -> Value {
        await withCheckedContinuation { continuation in
            Task(priority: priority) {
                await continuation.resume(returning: work())
            }
        }
    }
}
