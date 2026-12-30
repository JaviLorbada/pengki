import PengkiKit

/// The words of the question about quitting during a clean: how far it is,
/// and what each answer leaves.
struct QuitPrompt: Equatable {
    let title = "Quit while cleaning?"
    let message: String

    init(_ progress: CleanProgress) {
        let place = progress.count > 1 ? ", \(progress.number) of \(progress.count)" : ""
        let left = progress.count - progress.number
        let finishing = switch left {
        case 0:
            "It can finish first."
        case 1:
            "It can finish this one first, and leave the other as it is."
        default:
            "It can finish this one first, and leave the other \(left) as they are."
        }
        self.message = """
        Pengki is cleaning \(progress.item.name)\(place).

        \(finishing) Quitting now can leave it partly cleaned. The next scan shows what is left.
        """
    }
}
