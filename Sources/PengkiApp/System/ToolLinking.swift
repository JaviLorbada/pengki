/// The link that puts the command line tool inside the app on the person's
/// `PATH`. It's on disk, where the person can change it as well, so it is
/// read, never kept. Tests keep what was asked, so none links anything in
/// the real home.
@MainActor
protocol ToolLinking {
    var status: ToolLinkStatus { get }
    /// Links the tool, unless the status says it can't.
    func link() throws
    /// Takes the link away, if it is this app's.
    func unlink() throws
}
