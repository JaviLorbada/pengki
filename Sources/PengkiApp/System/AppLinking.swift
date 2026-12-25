/// A link that puts a part of the app where the person's tools look for it:
/// the command line tool on their `PATH`, or the skill in a coding agent's
/// skills folder. It's on disk, where the person can change it as well, so
/// it is read, never kept. Tests keep what was asked, so none links anything
/// in the real home.
@MainActor
protocol AppLinking {
    var status: LinkStatus { get }
    /// Links the part, unless the status says it can't.
    func link() throws
    /// Takes the link away, if it is this app's.
    func unlink() throws
}
