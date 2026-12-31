import PengkiKit

extension AppCoordinator {
    /// Selects one of the biggest things on its own screen, once that shows.
    /// One the last listing no longer has leaves that screen as it was.
    func select(_ place: BigThing.Place) {
        switch place {
        case let .item(item, part):
            self.pass(self.scan.scanOrder.contains(item) ? item : nil) { self.overview.open(part, of: $0) }
        case let .xcode(path):
            self.pass(self.xcodes.xcodes.first { $0.path == path }) { self.xcodes.select($0) }
        case let .runtime(id):
            self.pass(self.runtimes.runtimes.first { $0.id == id }) { self.runtimes.select($0) }
        case let .simulator(id):
            self.pass(self.scan.extras?.simulators.first { $0.id == id }) { self.simulators.select($0) }
        case let .worktree(path):
            self.pass(self.worktrees.worktrees.first { $0.path == path }) { self.worktrees.select($0) }
        case let .android(_, path):
            self.pass(self.android.entries.first { $0.path == path }) { self.android.select($0) }
        case let .agent(_, kind):
            self.pass(self.agents.tool?.parts.first { $0.kind == kind }) { self.agents.select($0) }
        case .found:
            // No other screen lists it.
            break
        }
    }

    /// Hands `row` to `select` if it is still listed.
    private func pass<Row>(_ row: Row?, to select: (Row) -> Void) {
        if let row {
            select(row)
        }
    }
}
