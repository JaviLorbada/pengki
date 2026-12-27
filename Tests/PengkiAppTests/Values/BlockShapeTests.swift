import PengkiKit
import SwiftUI
import Testing
@testable import PengkiApp

@Suite("A block's bites")
struct BlockShapeTests {
    private let block = CGRect(x: 56, y: 56, width: 230, height: 240)

    private func shape(portion: Double, in block: CGRect? = nil) -> BlockShape {
        BlockShape(bite: BlockBite(item: .derivedData, portion: portion, eaten: 0), in: block ?? self.block)
    }

    /// How much of the block `bites` of its mouthfuls cover, from 0 to 1.
    private func covered(_ shape: BlockShape, bites: Int) -> Double {
        let eaten = shape.mouthfuls.prefix(bites)
        let points = (0..<1600).map { index in
            CGPoint(
                x: shape.block.minX + (Double(index % 40) + 0.5) / 40 * shape.block.width,
                y: shape.block.minY + (Double(index / 40) + 0.5) / 40 * shape.block.height,
            )
        }
        return Double(points.count { point in eaten.contains { $0.contains(point) } }) / Double(points.count)
    }

    @Test
    func `each bite takes some more, and the last of a whole block leaves nothing`() {
        let shape = self.shape(portion: 1)
        let covered = (0...shape.count).map { self.covered(shape, bites: $0) }
        #expect(shape.count > 5)
        #expect(zip(covered, covered.dropFirst()).allSatisfy { $0 < $1 })
        #expect(covered.last == 1)
    }

    @Test
    func `the first bite is at the top left corner, and the last at the other end`() throws {
        let shape = self.shape(portion: 1)
        #expect(try #require(shape.mouthfuls.first).contains(CGPoint(x: self.block.minX + 1, y: self.block.minY + 1)))
        let far = CGPoint(x: self.block.maxX - 1, y: self.block.maxY - 1)
        #expect(!shape.mouthfuls.dropLast().contains { $0.contains(far) })
    }

    @Test(arguments: [0.0001, 0.35, 0.999])
    func `parts take at least a bite, about their share, and always leave some`(portion: Double) {
        let shape = self.shape(portion: portion)
        let covered = self.covered(shape, bites: shape.count)
        #expect(shape.count >= 1)
        #expect(covered < 1)
        #expect(portion < 0.1 || abs(covered - portion) < 0.15)
    }

    @Test
    func `a block with room for one bite goes in one, or two when some of it stays`() {
        let small = CGRect(x: 0, y: 0, width: 30, height: 20)
        #expect(self.shape(portion: 1, in: small).count == 1)
        let part = self.shape(portion: 0.5, in: small)
        #expect(part.count == 1)
        #expect(self.covered(part, bites: 1) < 0.8)
    }

    @Test(arguments: [CGSize(width: 230, height: 240), CGSize(width: 90, height: 130), CGSize(width: 30, height: 20)])
    func `every bite has crumbs, off what was left inside the block`(size: CGSize) {
        let block = CGRect(origin: CGPoint(x: 56, y: 56), size: size)
        let shape = self.shape(portion: 1, in: block)
        for bite in 1...shape.count {
            let edge = shape.crumbEdge(bite)
            #expect(edge.count > 1)
            #expect(edge.allSatisfy(block.insetBy(dx: -0.01, dy: -0.01).contains))
            let before = shape.mouthfuls.prefix(bite - 1)
            #expect(!edge.contains { point in before.contains { $0.contains(point) } }, "nothing is left there")
        }
        #expect(shape.crumbEdge(0).isEmpty)
        #expect(shape.crumbEdge(shape.count + 1).isEmpty)
    }
}
