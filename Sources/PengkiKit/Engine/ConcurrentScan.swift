import Synchronization

/// The window's run: up to `atOnce` jobs at a time, the items in the run's
/// order, then each listing as one more job. `done` goes out when the last
/// item finishes.
struct ConcurrentScan: Sendable {
    private let run: ScanRun
    /// How many jobs run at the same time.
    private let atOnce: Int

    private enum Job: Sendable {
        case item(Item)
        case listing(ScanListing)
    }

    init(run: ScanRun, atOnce: Int) {
        self.run = run
        self.atOnce = atOnce
    }

    func scan() async {
        let jobs = self.run.items.map(Job.item) + self.run.listings.map(Job.listing)
        let progress = Mutex((finished: 0, kilobytes: Int64(0)))

        await withTaskGroup(of: Void.self) { group in
            var pending = jobs.makeIterator()
            func perform(_ job: Job) async {
                switch job {
                case let .listing(listing):
                    await self.run.list(listing)
                case let .item(item):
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
            }
            for _ in 0..<self.atOnce {
                guard let job = pending.next() else {
                    break
                }

                group.addTask {
                    await perform(job)
                }
            }
            while await group.next() != nil {
                if Task.isCancelled {
                    group.cancelAll()
                    continue
                }
                if let job = pending.next() {
                    group.addTask {
                        await perform(job)
                    }
                }
            }
        }
        if self.run.items.isEmpty {
            self.run.done(kilobytes: 0)
        }
    }
}
