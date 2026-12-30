import PengkiKit

/// A clean as the menu bar panel asks for it, with or without a window open.
///
/// `CleaningModel` conforms. `MenuBarViewModel` takes it.
@MainActor
protocol PanelCleaning: AnyObject {
    /// Whether the window has nothing else to ask or say, and nothing is
    /// being cleaned.
    var canAsk: Bool { get }
    /// Asks to clean `items`, in the window: to quit Xcode first, or to
    /// confirm, when needed.
    func requestClean(_ items: [Item]) async
}
