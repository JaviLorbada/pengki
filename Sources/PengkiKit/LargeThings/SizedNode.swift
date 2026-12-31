/// A big folder or file, and the big ones right inside it. Smaller ones are
/// only in its size, so a home of millions of files leaves a tree of hundreds.
struct SizedNode: Sendable {
    let path: String
    let name: String
    let isFolder: Bool
    /// In `st_blocks`' 512 bytes.
    let blocks: Int64
    let newest: Int
    let leavesOut: Bool
    let children: [SizedNode]

    var kilobytes: Int64 {
        (self.blocks + 1) / 2
    }
}
