/// What someone chose when asked about quitting during a clean.
enum QuitAnswer {
    /// The item being cleaned goes to its end, no other starts, and Pengki quits.
    case finishItem
    case quitNow
    /// Pengki stays open and cleans the rest.
    case cancel
}
