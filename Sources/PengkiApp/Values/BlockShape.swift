import SwiftUI

/// The bites a clean takes out of an item's block, in points: mouthfuls
/// from the top left corner in, each round with tooth marks along its edge
/// and a little different from the last (`BiteNoise`). The last takes all
/// that is left, unless only parts go: then the rest stays, tooth marks and
/// all.
struct BlockShape {
    let block: CGRect
    /// What each bite covers, first to last, over the block's edges and the
    /// bites before it too.
    let mouthfuls: [Path]
    /// The edge of each mouthful, and the middle it goes round.
    private let edges: [[CGPoint]]
    private let centers: [CGPoint]
    /// How far from its middle a mouthful's edge is, about.
    private let radius: Double
    /// The least a mouthful is across, and the most of them a block takes, about.
    private let least = 34.0
    private let most = 11.0
    private let teeth = 13

    var count: Int {
        self.mouthfuls.count
    }

    init(bite: BlockBite, in block: CGRect) {
        let across = max(self.least, (block.width * block.height / self.most).squareRoot())
        var columns = max(1, Int((block.width / across).rounded()))
        var rows = max(1, Int((block.height / across).rounded()))
        let isPart = bite.portion < 1
        // A part leaves something, however small the block.
        if isPart, columns * rows == 1 {
            columns = block.width >= block.height ? 2 : 1
            rows = 3 - columns
        }
        let cell = CGSize(width: block.width / Double(columns), height: block.height / Double(rows))
        let middles = (0..<columns * rows).map { index in
            let column = CGFloat(index % columns) + 0.5
            let row = CGFloat(index / columns) + 0.5
            return CGPoint(x: column * cell.width, y: row * cell.height)
        }
        // From the corner in; a little less down than across, so no two are as far.
        let fromCorner = { (middle: CGPoint) -> CGFloat in middle.x + 0.9 * middle.y }
        let centers = middles.sorted { fromCorner($0) < fromCorner($1) }
        let count = isPart
            ? min(centers.count - 1, max(1, Int((bite.portion * Double(centers.count)).rounded())))
            : centers.count

        // Wide enough to reach the cell's corners, so no scraps are left between bites.
        let radius = hypot(cell.width, cell.height) / 2
        let teeth = self.teeth
        let edges = centers.prefix(count).enumerated().map { index, center in
            let noise = BiteNoise(item: bite.item, bite: index + 1)
            let turn = noise.value(0) * 2 * .pi
            let steps = teeth * 8
            return (0...steps).map { step in
                let along = Double(step) / Double(steps)
                let tooth = abs(sin(along * Double(teeth) * .pi)).squareRoot()
                let reach = radius * (0.98 + 0.1 * tooth + 0.04 * noise.value(1))
                let angle = turn + along * 2 * .pi
                let right: CGFloat = reach * cos(angle)
                let down: CGFloat = reach * sin(angle)
                return CGPoint(x: block.minX + center.x + right, y: block.minY + center.y + down)
            }
        }
        self.block = block
        self.edges = edges
        self.centers = centers.prefix(count).map { CGPoint(x: block.minX + $0.x, y: block.minY + $0.y) }
        self.radius = radius
        self.mouthfuls = edges.enumerated().map { index, edge in
            !isPart && index == count - 1 ? Path(block.insetBy(dx: -1, dy: -1)) : Path { $0.addLines(edge) }
        }
    }

    /// Where bite `bite`'s crumbs break off, counted from 1: along the edge
    /// it leaves, or for the last, the edge it bites into. A block that goes
    /// in one bite has neither, so there it is the block's own.
    func crumbEdge(_ bite: Int) -> [CGPoint] {
        guard bite >= 1, bite <= self.count else {
            return []
        }

        let isLeft = { (point: CGPoint) in
            self.block.contains(point) && !(0..<bite - 1).contains { self.takes(point, in: $0) }
        }
        let own = self.edges[bite - 1].filter(isLeft)
        guard own.count < 2 else {
            return own
        }

        let into = self.edges.prefix(bite - 1).flatMap { $0.filter(isLeft) }
        guard into.count < 2 else {
            return into
        }

        return [
            CGPoint(x: self.block.minX, y: self.block.maxY),
            self.block.origin,
            CGPoint(x: self.block.maxX, y: self.block.minY),
            CGPoint(x: self.block.maxX, y: self.block.maxY),
        ]
    }

    /// Whether mouthful `index`, from 0, covers `point`. Asked of about
    /// a thousand points a frame, so its path, which takes far longer, is only
    /// looked at for the ones near its edge.
    private func takes(_ point: CGPoint, in index: Int) -> Bool {
        let center = self.centers[index]
        let distance = hypot(point.x - center.x, point.y - center.y)
        guard distance > 0.97 * self.radius else {
            return true
        }

        return distance < 1.13 * self.radius && self.mouthfuls[index].contains(point)
    }
}
