/// Quitting during a clean, for `QuitModel`.
extension CleaningModel: CleanStopping {
    var progress: CleanProgress? {
        self.run.progress
    }

    func quitAsked() {
        self.run.quitAsked()
    }

    func stopAfterItem() {
        self.run.stopAfterItem()
    }

    func quitCancelled() {
        self.run.quitCancelled()
    }
}
