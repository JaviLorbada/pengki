/// The report's run, as the bash script ran: one item after another, `done`,
/// then each listing. The command line's, under either name.
struct SerialScan {
    private let run: ScanRun

    init(run: ScanRun) {
        self.run = run
    }

    func scan() async {
        var totalKilobytes: Int64 = 0
        for item in self.run.items {
            if Task.isCancelled {
                return
            }
            guard let result = await self.run.measure(item) else {
                return
            }

            if !result.isEmpty {
                totalKilobytes += result.kilobytes
            }
        }

        self.run.done(kilobytes: totalKilobytes)

        for listing in self.run.listings where !Task.isCancelled {
            await self.run.list(listing)
        }
    }
}
