SHELL := /bin/bash

.PHONY: build test check acceptance benchmark lint format analyze app release tidy

# The heavy ones take turns with every other checkout's on this Mac.
turn := ./Scripts/turn.sh

build:
	$(turn) swift build

# Swift Testing, in parallel: every test makes its own temp folder and fakes.
# FILTER=WorktreeTests runs only the tests whose names match.
test:
	$(turn) swift test --parallel $(if $(FILTER),--filter "$(FILTER)")

# Lint, the tests and, with DOTFILES, the acceptance suite, all at once after
# one build.
check:
	$(turn) ./Scripts/check.sh

# The bash script's bats suite against the binary, then both side by side on a
# fake home. Needs DOTFILES pointing at a checkout of the dotfiles repository.
acceptance:
	$(turn) ./Scripts/bats.sh
	RUN=1 $(turn) ./Scripts/compare.sh

# The tool's report timed on a large fake home in a temp folder: the median
# of five runs.
benchmark:
	$(turn) ./Scripts/benchmark.sh

lint:
	./Scripts/lint.sh lint

format:
	./Scripts/lint.sh format

# SwiftLint's analyzer rules, which need a clean build's log: unused imports
# and declarations.
analyze:
	$(turn) ./Scripts/lint.sh analyze

app:
	$(turn) ./Scripts/package_app.sh release

release:
	./Scripts/build_release.sh

# The git worktrees whose work is on main, and why the others stay. REMOVE=1
# removes those that can go; HERE=1 looks only at the one it runs in,
# and doesn't keep it for being used in the last day.
tidy:
	./Scripts/tidy.sh $(if $(filter 1,$(HERE)),--here) $(if $(filter 1,$(REMOVE)),--remove)
