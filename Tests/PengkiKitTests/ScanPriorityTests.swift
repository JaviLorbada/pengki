import Darwin
import Dispatch
import Foundation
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

    @Test(arguments: [
        (TaskPriority.utility, DispatchQoS.QoSClass.utility),
        (.userInitiated, .userInitiated),
    ])
    func `a read on a thread of its own has a low priority only for a low priority task`(
        priority: TaskPriority,
        quality: DispatchQoS.QoSClass,
    ) async {
        let read = await self.run(at: priority) {
            await DetachedRead { DispatchQoS.QoSClass(rawValue: qos_class_self()) }.value()
        }

        #expect(read == quality)
    }

    /// A thread's priority doesn't reach the tool it starts, so this asks the
    /// tool. macOS runs a process at 31 unless told otherwise, and at 20 at
    /// most at utility. GitHub's Macs run every process of a job that low, so
    /// the usual priority is the one of a shell the test starts itself.
    @Test(arguments: [TaskPriority.utility, .userInitiated])
    func `a tool, and what that tool starts, run at a low priority only for a low priority task`(
        priority: TaskPriority,
    ) async throws {
        let script = "ps -o pri= -p $$; /bin/sh -c 'ps -o pri= -p $$; true'; true"
        let output = await self.run(at: priority) {
            await LiveProcessRunner(environment: [:]).run("/bin/sh", ["-c", script])?.text
        }
        let areLow = try self.areLow(#require(output))

        let isUsuallyLow = try self.areLow(self.plainShell(script))
        #expect(areLow == (priority == .utility ? [true, true] : isUsuallyLow), "\(output ?? "")")
    }

    /// Whether each priority `ps` printed is as low as utility's.
    private func areLow(_ output: String) -> [Bool] {
        output.split(whereSeparator: \.isWhitespace).compactMap { Int($0) }.map { $0 <= 20 }
    }

    /// What a shell prints when Foundation starts it, with nothing said
    /// about its priority.
    private func plainShell(_ script: String) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", script]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.start()
        let output = try pipe.fileHandleForReading.readToEnd() ?? Data()
        process.waitUntilExit()
        return String(decoding: output, as: UTF8.self)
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
