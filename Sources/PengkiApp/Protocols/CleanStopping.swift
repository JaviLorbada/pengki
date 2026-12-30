/// A clean as quitting sees it: how far it is, stopping it after the item it
/// is on, or letting it go on.
///
/// `CleaningModel` conforms. `QuitModel` takes it.
@MainActor
protocol CleanStopping: AnyObject {
    /// Whether a clean or a Put Back has the rows.
    var isCleaning: Bool { get }
    /// How far a clean is; nil during a Put Back, and before the first item.
    var progress: CleanProgress? { get }
    /// Quitting waits on the clean, so once it ends it shows no notice: one
    /// over the window would keep the app from quitting.
    func quitAsked()
    /// The same, and no other item starts.
    func stopAfterItem()
    /// Nobody is quitting after all: the clean takes the rest too.
    func quitCancelled()
}
