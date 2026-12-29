/// An answer several parts of a scan need, worked out once: whoever asks
/// first starts the work, and the others wait for the same answer. All of
/// them belong to one scan, so cancelling any of them cancels the work.
actor SharedAnswer<Value: Sendable> {
    private var work: Task<Value, Never>?

    func value(_ answer: @escaping @Sendable () async -> Value) async -> Value {
        let work = self.work ?? Task {
            await answer()
        }
        self.work = work
        return await withTaskCancellationHandler {
            await work.value
        } onCancel: {
            work.cancel()
        }
    }
}
