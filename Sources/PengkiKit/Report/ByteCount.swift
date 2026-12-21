/// A size as the JSON report writes it: a number of bytes, or null when it
/// isn't known, never 0 in its place.
struct ByteCount: Encodable {
    private let bytes: Int64?

    init(_ bytes: Int64?) {
        self.bytes = bytes
    }

    /// A size as the kit measures it, nil when it didn't. One that isn't
    /// fully known still says what could be measured, unless nothing could.
    init(kilobytes: Int64?, isKnown: Bool) {
        self.init(kilobytes.flatMap { isKnown || $0 > 0 ? $0 * 1024 : nil })
    }

    func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(self.bytes)
    }
}
