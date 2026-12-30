/// What this session cleaned, as the status line reads it.
extension CleaningModel: CleaningTotals {
    var trashedThisSession: Int64 {
        self.totals.trashedKilobytes
    }

    var deletedThisSession: Int64 {
        self.totals.deletedKilobytes
    }
}
