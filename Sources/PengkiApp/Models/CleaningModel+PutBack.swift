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

    /// Moves the folders cleaned from `item` since the scan back where they
    /// were, and onto its list. One that can't come back can be tried again.
    func putBackFolders(of item: Item) async {
        let taken = self.unrecognized.cleans[item]?.taken ?? []
        guard let putBack = await self.unrecognized.putBack(of: item) else {
            return
        }

        self.earlier.tried(taken.map(\.outcome), putBack)
        self.tell(putBack)
    }

    /// Shows what a put back couldn't move, when there is any.
    func tell(_ putBack: PutBackOutcome) {
        self.show(CleanNotice(putBack, tilde: self.scan.tilde))
    }
}
