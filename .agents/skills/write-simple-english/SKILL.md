---
name: write-simple-english
description: How to write and check a text for Pengki in short, exact English that a person can't misread, with one meaning for each of Pengki's words. Use it when you write or change a document, a pull request, a "How to try it" step, a line in changes, a warning or question in the app, or a message to the maintainer.
---

# Write simple English here

Many people who read about Pengki have English as a second language, and a
misread sentence can cost them files. So we follow the principles of
[ASD-STE100 Simplified Technical English](https://www.asd-ste100.org), a standard
from aerospace manuals. What follows is our own wording for Pengki, not the
standard. Never call a text here "STE", compliant or certified.

## Where

| Text | How much |
|---|---|
| Warnings, questions and safety rules, `docs/safety.md` too | All of it, most strictly |
| Steps: "How to try it", guides, skills | All of it |
| Other docs, pull requests, `changes`, messages to the maintainer | All of it |
| Release notes | Short sentences and Pengki's words; [their voice](../../../docs/releasing.md#release-notes) stays |
| Code, comments, commit subjects, quotes, `devclean`'s output | Not needed |

It is for new text, and for a sentence you change anyway. Old text isn't wrong:
don't rewrite it in passing.

## Facts come first

Keep every name, figure, path, command, condition and exception, and the reason
for a warning. If a shorter sentence loses one, write two sentences. "May",
"at least" and "couldn't tell" are facts too. Use a control's name exactly as the
screen shows it, even when the list below prefers another word.

## Checklist

1. **Short.** At most 20 words in a step or a warning, and 25 elsewhere.
2. **One thing at a time.** One instruction in a sentence, one subject in a
   paragraph. Three or more steps or conditions make a list.
3. **Say who acts.** "Pengki keeps the folder", not "the folder is kept". Use the
   passive only when nobody knows who, or it doesn't matter.
4. **Simple tenses.** "Pengki asks", "asked" or "will ask", not "would have been
   asking". Tell people what to do with a command: "Quit Xcode."
5. **One word, one meaning.** Use the words below. Don't change a word for variety.
6. **No long strings of nouns.** Past three, open them up: "the date of the last
   scan of a worktree", not "the worktree last scan date".
7. **Whole sentences.** Keep "the", "a" and "that". Check that each "it" can mean
   only one thing, and repeat the name if not.
8. **Plain verbs.** No idioms or jokes, and one exact verb where there is one:
   "continue", not "carry on".
9. **Warnings start with what to do, or when it applies.** Then say what can be
   lost, and why. "Check the folder before you clean it. Edits in a cloned
   repository are lost when the Trash is emptied."

We leave the standard in one place: "don't" and "can't" are fine, since the app
talks that way.

## Pengki's words

| Word | Its one meaning | Not |
|---|---|---|
| scan | Look for what can be cleaned, and measure it. A scan deletes nothing | check, sweep |
| item | One row that Pengki can clean, such as DerivedData | entry |
| cache | Files that a tool can make or download again | junk, leftovers |
| build folder | A folder that a build makes in a project | artifacts, output |
| project folder | A folder where Pengki looks for projects | root, workspace |
| worktree | A git worktree: a second working folder of a repository | checkout, clone |
| mark | Choose what the next clean takes | tick, select, pick |
| clean | Take what is marked, to the Trash or for good. Say which when it matters | sweep, purge |
| move to the Trash | Put a folder in the Trash. It can come back until the Trash is emptied | delete, trash |
| delete for good | Delete without the Trash. Nothing can bring it back | permanently delete, wipe |
| remove | Take away one worktree or runtime from its screen. Say where it goes | uninstall |
| erase | Empty a simulator, and keep the simulator | reset, clean |
| Put Back | Return what the app moved to the Trash, until Pengki quits | undo, restore |
| keep | Pengki decides not to clean something, and says why | leave alone, spare |
| skip | The person leaves an item out, in Settings or with `--skip` | ignore, exclude |
| quit, close | Quit an app. Close a window | exit, kill, go |
| free | Get disk space back | reclaim, save |
| unused | Not used for the number of days in Settings | stale, old, dusty |
| flag | The orange sign on something unused | alert |
| warning | The yellow sign, or a sentence, about something you can lose | notice |

"Go" is the word to watch. In our older texts a folder, an app and a commit can all
"go". In new text, say what happens: deleted, moved to the Trash, or quit.

### Where the app has two words for one thing

Use the first word in new text, unless you name what is on the screen. Changing the
app is a decision for the maintainer.

| Use | The app also says | Where |
|---|---|---|
| mark | tick | "Mark all" and "Clean marked", but "The folders you ticked weren't cleaned" |
| delete for good | permanently delete | Settings, but the questions about simulators |
| keep | leave alone, skip | "Kept" in the inspector, "Some things were left alone", "Skipped …" |
| free | reclaimable | "This frees 7 GB", but "reclaimable" in the ring |
| unused | gathering dust | The flags, but the filter in Biggest things |

Some words have two meanings on the screen. "Cache" is an item, and also a group of
items in the sidebar. "Remove" deletes a runtime for good, but can move a worktree to
the Trash. "Keeps" is also what a tool stores. Add the words that make it clear.

## Check a text

1. List the facts of the old text, or of the change. Find each one in the new text.
2. Find the sentences that are too long. This prints those over 25 words, and
   misses some in tables:

   ```bash
   perl -0777 -ne 's/^---\n.*?\n---\n//s; s/```.*?```//gs; s/\n(?=\s*(?:[-*#|]|\d+\.|\n))/.\n/g; s/\s+/ /g;
     for (split /(?<=[.!?:])[*"”)]*\s+/) { my $n = () = /\S+/g; print "$n: $_\n" if $n > 25 }' <file>
   ```

3. Read each "it", "this" and "go". Ask what else it could mean.
4. Compare the words for actions with the list above.
5. Read a warning as someone in a hurry. Do they know what to do from its first
   sentence?

The full rules and the dictionary are only in the official document, which the
[site](https://www.asd-ste100.org) gives free on request. Don't copy from it here:
ASD owns the copyright, and this repository is public.
