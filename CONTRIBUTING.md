# Contributing

Thanks for taking a look. Pengki has one maintainer, so a few notes first
save us both time.

## Issues

- **A bug:** say what you did, what you expected and what happened, with
  your macOS version and Pengki's, from its About window or
  `pengki --version`. In the app, Help > Report a Problem… fills both in. If
  you can, add the output of `pengki` on its own, which only reports.
- **Pengki deleted something it shouldn't, or could lose someone's data:**
  please don't open a public issue. Report it privately, as
  [SECURITY.md](SECURITY.md) says.
- **An idea:** open an issue, or choose Help > Suggest an Idea… in the app,
  and describe the problem it solves.

## Pull requests

- For anything bigger than a small fix, open an issue first, so we agree on
  the change before you build it.
- [AGENTS.md](AGENTS.md) has the project's rules, for people and coding agents
  alike. [docs/development.md](docs/development.md) has the setup and the
  three test layers.
- Before you open it, run `make lint test`, and
  `make acceptance DOTFILES=<dotfiles checkout>` if the command line tool
  changed.
- Say what changed and why, and which commands you ran. For a change people
  can see, add screenshots from before and after:
  `WIDTH=1280 Scripts/snapshot.sh` takes the window's, and
  `Scripts/snapshot.sh <folder> menubar-light` the menu bar's.
- For anything a user would notice, add a file named after it, such as
  `changes/reveal-in-finder-menu.md`, with a line that starts with `- `. The
  next release moves it into [CHANGELOG.md](CHANGELOG.md).

## Safety while you work

Never run `pengki --run`, or clean from a development build of the app,
against your real home folder, and never pass `--yes` outside the tests. The
tests and `Scripts/snapshot.sh` use a fake home in a temp folder.

## License

By contributing, you agree that your contributions are licensed under the
[MIT license](LICENSE).
