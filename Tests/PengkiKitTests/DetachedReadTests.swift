import Dispatch
import Testing
@testable import PengkiKit

@Suite("A read on a thread of its own")
struct DetachedReadTests {
    @Test
    func `what the read returns reaches the task that waits for it`() async {
        #expect(await DetachedRead { "main" }.value() == "main")
    }

    @Test
    func `cancelling the task ends the wait for a read that doesn't return`() async {
        let release = DispatchSemaphore(value: 0)
        let (started, reading) = AsyncStream<Void>.makeStream()
        let read = DetachedRead {
            reading.finish()
            // Long enough for the test to get its turn to cancel, whatever
            // else runs, and a wait that isn't ended still fails.
            return release.wait(timeout: .now() + 120) == .success
        }
        let waiting = Task {
            await read.value()
        }
        for await _ in started {}

        waiting.cancel()

        #expect(await waiting.value == nil)
        release.signal()
    }

    @Test
    func `a task cancelled before the read starts none`() async {
        let read = DetachedRead {
            Issue.record("read for a task already cancelled")
        }
        let waiting = Task {
            // Ends as soon as the task is cancelled.
            try? await Task.sleep(for: .seconds(10))
            return await read.value() == nil
        }
        waiting.cancel()
        #expect(await waiting.value)
    }
}
