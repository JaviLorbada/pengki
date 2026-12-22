import Observation
import PengkiKit

/// The Xcode versions screen's own state: the Xcode selected, what the
/// screen says under its title, and Reveal in Finder.
@MainActor
@Observable
final class XcodesViewModel {
    /// The Xcode selected, by its path.
    private(set) var selectedPath: String?
    private let scan: any Listings
    private let finder: any FileRevealing

    init(scan: any Listings, finder: any FileRevealing) {
        self.scan = scan
        self.finder = finder
    }

    var xcodes: [InstalledXcode] {
        self.scan.extras?.xcodes ?? []
    }

    /// The selected Xcode, or the one in use, or the first.
    var current: InstalledXcode? {
        self.xcodes.first { $0.path == self.selectedPath }
            ?? self.xcodes.first(where: \.isSelected)
            ?? self.xcodes.first
    }

    func select(_ xcode: InstalledXcode) {
        self.selectedPath = xcode.path
    }

    /// A row's and the inspector's Reveal in Finder.
    func reveal(_ xcode: InstalledXcode) {
        self.finder.reveal(xcode.path)
    }

    /// Selects the Xcode above or below the one shown, as an arrow key does,
    /// and gives its path, for the list to scroll to.
    func select(_ move: RowMove) -> String? {
        guard let xcode = move.row(in: self.xcodes, from: self.current?.id) else {
            return nil
        }

        self.select(xcode)
        return xcode.id
    }

    var subtitle: String {
        StatusText.xcodes(self.scan.extras?.xcodes, isLoading: self.scan.isLoadingExtras)
    }
}
