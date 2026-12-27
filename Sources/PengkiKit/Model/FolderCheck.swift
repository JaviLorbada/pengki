/// What a look through a folder Xcode didn't make found, for the question
/// before a clean, and which folder that was: another can take its path
/// before the answer.
public struct FolderCheck: Sendable, Equatable {
    /// Which git repositories it is or holds.
    public let repository: RepositoryFinding
    /// Whether nothing was there any more.
    public let isGone: Bool
    /// The folder looked through; nil when it can't be told, and then a
    /// clean takes nothing.
    let id: FileID?

    init(repository: RepositoryFinding, id: FileID?, isGone: Bool = false) {
        self.repository = repository
        self.isGone = isGone
        self.id = id
    }

    /// A look that couldn't be taken.
    public init() {
        self.init(repository: .unknown, id: nil)
    }
}
