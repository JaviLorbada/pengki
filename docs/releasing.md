# Releasing

Releases are tag driven: pushing a `v*` tag runs `.github/workflows/release.yml`,
which builds the command line tool and the app, signs and notarizes them, and
publishes a GitHub release with notes from `CHANGELOG.md` and the appcast the
app updates from. Nothing is published from a laptop.

## Steps

1. **Changelog.** Move the lines of every file in `changes` into a new section
   at the top of `CHANGELOG.md`, `## <version>`, delete the files, and rewrite
   the lines as [Release notes](#release-notes) says. A file left in `changes`
   stops the release, and its rehearsal. End the section with a
   `### Before and after` table: a row for each change a person can see,
   with the screenshots from its pull request's own table, by their
   `user-attachments` URLs, so the repository gains no images. Something
   new has no Before.
2. **Version.** Set `MARKETING_VERSION` in `version.env`, and `BUILD_NUMBER` to
   the date and time in UTC, `date -u +%Y%m%d%H%M`. Set the same two in
   `Sources/PengkiKit/Support/ProductInfo.swift`, `version` and `build`; a
   test fails until they match.
3. **Checks.** `make lint test`, `make acceptance DOTFILES=<dotfiles checkout>`
   and `Scripts/try_update.sh`, which tries an update ([Updates](#updates)).
   Commit, and merge it to main through a pull request.
4. **Rehearse.** Run the Release workflow by hand; it builds main, and is a
   dry run by default. If it writes no appcast, a secret is missing and the
   tag would fail:

   ```bash
   gh workflow run release.yml
   ```

   It builds, signs when it can, writes the appcast, and keeps the zips, the
   appcast and the notes as workflow artifacts. Download them, open the app,
   run the tool and the copy inside the app,
   `Pengki.app/Contents/Helpers/pengki`, read the notes and the appcast.
5. **Tag.** The workflow refuses a tag that doesn't match `version.env`:

   ```bash
   git fetch origin
   git tag -a v<version> -m "Pengki <version>" <the commit you rehearsed>
   git push origin v<version>
   ```

6. **Homebrew.** Wait until the release is on GitHub. Then point
   [the tap](https://github.com/JaviLorbada/homebrew-tap)'s cask at it, from a
   checkout of the tap. The script writes the version and the app zip's SHA-256,
   and shows what changed:

   ```bash
   git -C <tap checkout> pull
   Scripts/update_tap.sh <tap checkout>
   git -C <tap checkout> commit -am "Pengki <version>"
   git -C <tap checkout> push
   ```

   Change `Casks/pengki.rb` by hand too when the release needs a newer macOS,
   moves the tool inside the app, or keeps data in a new folder (`zap`). In a new
   checkout, turn on its commit check first:
   `git config core.hooksPath .githooks`.

## Release notes

A version's section of `CHANGELOG.md` is its release page and the text of
the update window, so it is written for the people who read them. Pull
requests add plain, precise lines, a file each in `changes`; the release
rewrites them in three parts:

- **`### ✨ Highlights`**: three to five, the changes worth telling a friend
  about. Each is a bold headline of a few words, saying what the person
  gets, then a plain sentence or two.
- **`### 🧹 Also in this release`**: one short line for each other change.
- **`### Before and after`**: last, as step 1 says. The release page shows
  it; the update window leaves it out.

The words:

- Say what the person gets, not how it works: no type names, settings
  plumbing or figures like contrast ratios.
- Upbeat, but true: "faster" or "smoother" only when a pull request
  measured it.
- Every file in `changes` gets a line, in one part or the other. Tests,
  refactors and CI get none.
- Links are whole URLs: a relative one with an anchor isn't completed.
- One emoji leads each line, from this set, always with the same meaning:

  | Emoji | Means |
  |---|---|
  | 🍩 | the ring, and delight |
  | ⚡ | faster or smoother, as measured |
  | 🛟 | safety: what Pengki leaves alone, or leaves to you |
  | 🤖 | coding agents |
  | 💻 | the command line tool |
  | ⌨️ | the keyboard |
  | 📂 | an item's folders, and finding them in Finder |
  | ♿ | accessibility |
  | 🐞 | a fix |
  | 🔍 | finding more space |
  | 🕰️ | last use |
  | ↕️ | sorting |
  | 🗂️ | worktrees |
  | 🔐 | macOS permissions |
  | 🧭 | getting around the window |
  | 📊 | what you cleaned |

  A meaning none of these has gets a new emoji here first.

Part of 0.12.0's:

```markdown
## 0.12.0

### ✨ Highlights

- 🕰️ **Spot what you haven't touched in ages.** Every item shows when you
  last used it, and anything idle for a month gets an orange flag.
- 🤖 **See what your AI tools leave behind.** Claude and Codex get their own
  place in the sidebar, with what each keeps on your Mac. Pengki only looks,
  and never touches their settings or sign-ins.
- 🛟 **You decide every clean.** Nothing starts ticked, so Pengki cleans only
  what you pick.
- 🍩 **Watch the space come back.** The ring's total counts down live as each
  item goes.

### 🧹 Also in this release

- ↕️ Sort by last use, and Pengki remembers your choice.
- ♿ Flags stand out without color, and with Increase Contrast.
- ⚡ Xcode versions, runtimes and simulators show up a second or two into a
  scan.
- 🗂️ Worktrees holding a `.env` or other files git ignores now stay put.
- 🔐 Pengki tells you when macOS keeps it out of a folder, and how to let it
  in.
```

## Locally

`make release` empties `dist/` and builds the same zips there, signed ad hoc
unless `DEVELOPER_ID_APPLICATION` is set. It notarizes them too with the
credentials at the end of [Notarizing](#notarizing).
`NOTARY_KEYCHAIN_PROFILE`, a profile saved with
`xcrun notarytool store-credentials`, can stand in for the three `ASC_` ones.

## Notarizing

Signing with Developer ID and notarizing take:

1. **Apple Developer Program** membership, for a Developer ID.
2. **A Developer ID Application certificate**: create it in Xcode (Settings >
   Accounts > Manage Certificates) or on developer.apple.com, then export it
   from Keychain Access with its private key as a `.p12`, with a password.
3. **An App Store Connect API key** for notarization: App Store Connect >
   Users and Access > Integrations > App Store Connect API, a key with the
   Developer role. Note its **Key ID** and the **Issuer ID** above the list,
   and download the `AuthKey_<KeyID>.p8` file, which Apple offers only once.
4. **GitHub secrets**, in the repository's `release` environment (Settings >
   Environments), so only the release job can read them:

   | Secret | Value |
   |---|---|
   | `MACOS_SIGNING_P12` | the `.p12`, base64: `base64 -i DeveloperID.p12 \| pbcopy` |
   | `MACOS_SIGNING_P12_PASSWORD` | the `.p12`'s password |
   | `ASC_KEY_ID` | the Key ID |
   | `ASC_ISSUER_ID` | the Issuer ID |
   | `ASC_PRIVATE_KEY_P8` | the text of the `.p8` file |

With all five set, the release workflow signs the app and the tool with the
hardened runtime and a secure timestamp, notarizes both, staples the ticket
to the app and checks it with `spctl`. A new team's first submissions can
take hours, and the job waits up to 350 minutes; later ones take minutes.
Without the secrets a rehearsal signs ad hoc, and says so on the run and in
the notes, and a tag stops before publishing.

Locally, the same happens with `make release` when
`DEVELOPER_ID_APPLICATION` (the identity's full name, as
`security find-identity -v -p codesigning` prints it), `ASC_KEY_ID`,
`ASC_ISSUER_ID` and `ASC_PRIVATE_KEY_P8` (the `.p8`'s path) are set. App
Sandbox stays off, and no entitlements are needed: the app reads other
tools' caches and runs simctl and brew. The command line tool and Sparkle's
helpers and framework, inside the app, are signed with the same identity
before it, and the app's notarization covers them.

## Updates

The app updates itself with [Sparkle](https://sparkle-project.org), since
0.7.0. Every copy reads the appcast attached to the latest release,
`https://github.com/JaviLorbada/pengki/releases/latest/download/appcast.xml`,
which offers the newest app zip and the EdDSA signature that proves it came
from here. The command line tool doesn't update itself.

- **The feed and the public key** are `UPDATE_FEED_URL` and
  `UPDATE_PUBLIC_KEY` in `version.env`, which `Scripts/package_app.sh`
  writes into the Info.plist as `SUFeedURL` and `SUPublicEDKey`. A
  development build has no feed. Don't change the public key: every installed
  copy trusts it. The last point is the one exception.
- **The private key** was made with Sparkle's `generate_keys --account
  devsweep`, in the login keychain of the Mac that ran it. Keep a copy
  somewhere safe, such as a password manager: export it with
  `generate_keys --account devsweep -x <file>`, store it, and delete the
  file. Sparkle's tools are in `.build/artifacts/sparkle/Sparkle/bin` once
  SwiftPM has resolved the package.
- **The secret.** The release workflow's Appcast step reads the private key
  from `SPARKLE_PRIVATE_KEY`, in the `release` environment beside the signing
  secrets:

  ```bash
  key="$(mktemp -d)/sparkle.key" # Outside the checkout.
  generate_keys --account devsweep -x "$key"
  gh secret set SPARKLE_PRIVATE_KEY --env release < "$key"
  rm "$key"
  ```

- **The appcast.** After the build, `Scripts/appcast.sh` runs Sparkle's
  `generate_appcast` on the app zip: one update, its EdDSA signature, and
  this version's section of `CHANGELOG.md` without the Before and after
  table, for the update window. `Scripts/check_appcast.swift` then checks the
  signature against `UPDATE_PUBLIC_KEY`, so a wrong secret fails the release
  rather than every copy's update. A tag without the secret, or without
  notarizing, stops before publishing: the release would be the latest, and
  installed copies would find no appcast there.
- **Trying it** on this Mac: `Scripts/try_update.sh` builds this checkout as
  Pengki Dev, copies it with a lower build number, serves the newer from a
  local appcast, and opens the older. Choose Check for Updates…, Install
  Update and Install and Relaunch, and it says whether the copy became the
  new build. `AUTOMATIC=1` needs no clicks. With `REMIND=1`, wait for the menu
  bar item's dot and choose Update Available… in its panel instead of Check
  for Updates…. The update is signed with a throwaway key pair; with
  `DEVELOPER_ID_APPLICATION`, both copies are signed as a release is.
- **Asking first.** The app leaves `SUEnableAutomaticChecks` out, so Sparkle
  asks on the second launch whether to check automatically; Settings >
  General changes the answer. It never sends a system profile.
- **If the private key is lost,** a release can still change the EdDSA key,
  because the app is also signed with a Developer ID: Sparkle accepts an
  update that changes one of the two, never both at once. Make a new pair,
  put the new public key in `version.env` and the new private key in the
  secret, and sign that release with the same Developer ID.
