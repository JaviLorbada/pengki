/// Whether the window stays still, asked as something in it changes. A view
/// that read it to draw would draw the whole window once more as the panel's
/// clean ends, while the first bites move.
struct Stillness {
    private let cleaning: CleaningModel?

    /// Without a clean to ask, as in the panel, everything moves.
    init(cleaning: CleaningModel? = nil) {
        self.cleaning = cleaning
    }

    @MainActor
    var isStill: Bool {
        self.cleaning?.isCleaningForPanel ?? false
    }
}
