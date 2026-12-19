import Synchronization

/// The window's run: up to `atOnce` items at a time, in the run's order,
/// with each listing alongside them from the start, so those screens fill
/// in without waiting for the items. `done` goes out when the last item
/// finishes.
struct ConcurrentScan: Sendable {
    private let run: ScanRun
    /// How many items are measured at the same time.
    private let atOnce: Int

    init(run: ScanRun, atOnce: Int) {
        self.run = run
        self.atOnce = atOnce
    }

    func scan() async {
        await withTaskGroup(of: Void.self) { listings in
            for listing in self.run.listings {
                listings.addTask {
                    await self.run.list(listing)
                }
            }
            await self.measureItems()
        }
        if self.run.items.isEmpty {
            self.run.done(kilobytes: 0)
        }
    }

    private func measureItems() async {
        let progress = Mutex((finished: 0, kilobytes: Int64(0)))

        await withTaskGroup(of: Void.self) { group in
            var pending = self.run.items.makeIterator()
            func measure(_ item: Item) async {
                guard let result = await self.run.measure(item) else {
                    return
                }

                let (finished, total) = progress.withLock { state in
                    state.finished += 1
                    if !result.isEmpty {
                        state.kilobytes += result.kilobytes
                    }
                    return (state.finished, state.kilobytes)
                }
                if finished == self.run.items.count {
                    self.run.done(kilobytes: total)
                }
            }
            for _ in 0..<self.atOnce {
                guard let item = pending.next() else {
                    break
                }

                group.addTask {
                    await measure(item)
                }
            }
            while await group.next() != nil {
                if Task.isCancelled {
                    group.cancelAll()
                    continue
                }
                if let item = pending.next() {
                    group.addTask {
                        await measure(item)
                    }
                }
            }
        }
    }
}
