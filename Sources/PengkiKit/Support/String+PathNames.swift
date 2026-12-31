extension String {
    /// The names a path goes through, from its start. Split in bytes, as the
    /// disk does: a slash and an accent after it are one `Character`.
    var pathNames: [String] {
        self.utf8.split(separator: UInt8(ascii: "/")).map { String(decoding: $0, as: UTF8.self) }
    }
}
