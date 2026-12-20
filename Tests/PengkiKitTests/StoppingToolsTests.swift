import Testing
@testable import PengkiKit

@Suite("Stopping tools")
struct StoppingToolsTests {
    @Test(.timeLimit(.minutes(1)))
    func `a cancelled wait ends at once, though a tool is still ending`() async throws {
        let stopping = StoppingTools()
        stopping.began()
        let cancelledFirst = Task {
            while !Task.isCancelled {
                await Task.yield()
            }
            await stopping.ended()
        }
        cancelledFirst.cancel()
        await cancelledFirst.value

        let cancelledWhileWaiting = Task {
            await stopping.ended()
        }
        try await Task.sleep(for: .milliseconds(100))
        cancelledWhileWaiting.cancel()
        await cancelledWhileWaiting.value
        stopping.finished()
    }
}
