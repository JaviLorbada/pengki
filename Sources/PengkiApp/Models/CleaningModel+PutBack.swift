import PengkiKit

extension CleaningModel {
    /// Moves what cleaning `item` put in the Trash back where it was.
    func putBack(_ item: Item) async {
        await self.tell(self.bringBack(item))
    }

    /// Moves what parts cleans of `item` put in the Trash since the scan back where it was.
    func putBackParts(of item: Item) async {
        await self.tell(self.bringPartsBack(of: item))
    }

    /// Shows what a put back couldn't move, when there is any.
    func tell(_ putBack: PutBackOutcome) {
        self.show(CleanNotice(putBack, tilde: self.scan.tilde))
    }
}
