# Packaging

The repository is SwiftPM only, with no Xcode project. To work in Xcode,
open `Package.swift`.

## The app

```bash
Scripts/package_app.sh          # release build: build/Pengki Dev.app (make app)
Scripts/package_app.sh debug    # debug build: build/debug/Pengki Dev.app
```

Both are Pengki Dev, a development build with its own icon and last scan
(`~/Library/Application Support/Pengki Dev`), so it runs beside the Pengki
you installed and neither touches the other's data. Each has its own
settings, under its own bundle id: `com.javilorbada.devsweep.dev` for the
release build, `com.javilorbada.devsweep.debug` for the debug one. The debug
build has the debug-only harnesses; `Scripts/snapshot.sh` uses it, so
captures never replace the bundle you open.

`OUTPUT=<folder>` puts the bundle somewhere else. Only
`Scripts/build_release.sh` packages the app people download, by running
`package_app.sh` with `FOR_RELEASE=1`.

`package_app.sh` builds the `PengkiApp` executable and wraps it in a bundle:

- **Info.plist** gets the name, bundle id, version and build number from
  `version.env`. Change them there, never in the plist. `ProductInfo.swift`
  holds the same ones for the code, and for the command line tool, which has
  no Info.plist; a test fails when the two disagree.
- **Which build it is** goes in the plist too: `PengkiCommit`, the short
  commit; `PengkiTreeDirty`, whether the tree had uncommitted changes;
  `PengkiReleaseSigned`, whether it was signed with a Developer ID; and
  `PengkiDevelopment`, whether it is a development build. About shows the
  commit, and so does the overview's status line unless the build is signed
  for release. To print it:
  `defaults read "$PWD/build/Pengki Dev.app/Contents/Info" PengkiCommit`.
- **The icon** is `docs/icon/AppIcon.icon`, or
  `docs/icon/development/AppIcon.icon` for Pengki Dev. Open either in Icon
  Composer to adjust the layers or replace an SVG; Pengki's own has
  monochrome layers for clear and tinted. `Scripts/compile_icon.sh` compiles
  it with Xcode's `actool` into `Assets.car`, and draws a flat `AppIcon.icns`
  for whatever reads only that. For a PNG as Finder shows it, run
  `swift Scripts/render_icon.swift <icon> <png> [side] [light|dark]`.
  The social preview uses the 1024-pixel `AppIcon.png` and the README uses
  `readme-light.png` and `readme-dark.png` at 256 pixels.
- **The command line tool** goes in `Contents/Helpers`, one of Apple's places
  for a helper tool. The other, `Contents/MacOS`, holds the app's executable,
  `Pengki`, which most Macs' disks can't tell from `pengki`. Settings >
  Command Line links `~/.local/bin/pengki` to it. Pengki Dev carries its own,
  and neither app touches a link to the other's.
- **Sparkle**, which updates the app, goes in `Contents/Frameworks`, copied
  with `ditto` so its symlinks stay, and the executable gets the rpath
  `@executable_path/../Frameworks` to find it there. Its XPC services are
  left out, as only a sandboxed app uses them, and so are its headers and
  module map. Its license is in `THIRD_PARTY_NOTICES.txt`, which goes in
  `Contents/Resources` beside Pengki's `LICENSE`.
- **The skill** a coding agent loads to ask `pengki` what takes up space,
  `skills/pengki/SKILL.md`, goes in `Contents/Resources/skills`. A test
  keeps its commands and fields to the ones the tool has.
- **The crunches**, `Sounds`, five short recordings of about 25 KB each, go
  in `Contents/Resources/Sounds`. `THIRD_PARTY_NOTICES.txt` says where they
  come from.
- **Updates**: only the app people download gets the feed in `version.env`,
  so a development build never offers to replace itself with a release.
  `FEED_URL=<url>` and `PUBLIC_KEY=<key>` give a development build a feed and
  a key of its own, as `Scripts/try_update.sh` does; the app people download
  ignores both. [releasing.md](releasing.md#updates) says how updates work.
- **The App Intents**, the actions Spotlight and Shortcuts offer, go in
  `Contents/Resources/Metadata.appintents`, where the system reads them.
  Xcode's `appintentsmetadataprocessor` writes them, and SwiftPM doesn't run
  it, so the script does. The script fails when the inputs aren't in SwiftPM's
  intermediates folder, as after a new Xcode moves it, or when no
  `extract.actionsdata` comes out: an app without its actions would still
  run, and ship. macOS reads a bundle's actions once it has opened;
  `/usr/bin/log show --last 5m --predicate 'process == "linkd"'` says when it
  has.
- **The signature** is ad hoc with the hardened runtime, enough to run the app
  on this Mac. When `DEVELOPER_ID_APPLICATION` names a Developer ID Application
  identity in the keychain, the script signs with it and a secure timestamp
  instead; `Scripts/sign-and-notarize.sh` then notarizes and staples. Either
  way it signs inside out: the command line tool, Sparkle's `Autoupdate` and
  `Updater.app`, then its framework, then the app. The hardened runtime loads
  only frameworks signed by the app's own team, which an ad hoc signature has
  none of, so an ad hoc build is signed with
  `com.apple.security.cs.disable-library-validation`; a Developer ID build
  needs no entitlements. App Sandbox stays off: the app has to read and clean
  other tools' caches.

The bundle replaces the one in `build/` only once it is signed, so a failed
build or signature leaves the previous one as it was.

Only `make release` notarizes, when it has the
[credentials](releasing.md#notarizing) too. A build that isn't notarized
opens on the Mac that built it, but once downloaded, Gatekeeper refuses it
until you allow it in System Settings > Privacy & Security.

## The command line tool

```bash
swift build -c release --product pengki      # .build/release/pengki
Scripts/install-cli.sh                       # link it into ~/.local/bin
Scripts/install-cli.sh --uninstall           # put back what was there
```

## Renaming

The product's names live in `version.env` and
`Sources/PengkiKit/Support/ProductInfo.swift`. The targets and their folders,
the scripts and the Homebrew files in `packaging/` carry the name too. The
bundle id keeps DevSweep's, so updates and settings carry over.
