/// Opens Finder on a file or folder, selected: what Reveal in Finder does.
/// One at a time: Finder opens a window for each folder it reveals in, so
/// an item's 42 build folders at once would open 42 windows. Live, Finder
/// does it; tests keep the paths, so none opens Finder.
@MainActor
protocol FileRevealing {
    func reveal(_ path: String)
}
