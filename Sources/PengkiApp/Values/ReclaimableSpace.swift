import PengkiKit

/// What Get Reclaimable Space answers: a sentence saying the total the
/// window and the menu bar show as reclaimable, and when the scan was. Read
/// from the scan as it is, so asking starts nothing.
struct ReclaimableSpace {
    let sentence: String

    init(_ tally: Tally, _ facts: StatusText.Facts) {
        let name = ProductInfo.name
        if let startupError = facts.startupError {
            self.sentence = startupError
        } else if facts.isScanning {
            self.sentence = "\(name) is scanning, \(facts.measured) of \(facts.items) items measured. Ask again once "
                + "it's done."
        } else if let date = facts.lastScan ?? facts.previousScanDate {
            let size = SizeText.of(kilobytes: tally.reclaimableKilobytes)
            self.sentence = "\(name) can free \(size), from its scan \(StatusText.relative(date, to: facts.now))."
        } else {
            self.sentence = "\(name) hasn't scanned yet."
        }
    }
}
