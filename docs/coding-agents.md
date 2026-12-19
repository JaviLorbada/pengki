# Coding agents and AI tools

Coding agents fill a Mac quietly: the history of every session, caches,
and the disk image of a sandbox. Pengki lists what each tool it knows keeps, part by part, with its
size. It only lists them: nothing here is cleaned yet, and the command
line's report doesn't change.

| Part | What Pengki counts |
|---|---|
| History | Past sessions: their transcripts and the files they changed. |
| Caches | What the tool downloads or works out again when it needs it, update downloads included. |
| Sandbox images | The disk images of the virtual machine the tool works in. |

| Tool | Where, from your home folder |
|---|---|
| Codex | History in `.codex/sessions` and `.codex/archived_sessions`; caches in `.codex/cache`, `Library/Caches/com.openai.codex`, and the app's web caches in `Library/Application Support/Codex` and `Library/Caches/Codex/Default`. |
| Claude | Caches in `Library/Caches/com.anthropic.claudefordesktop` and its `.ShipIt` folder, and the web caches in `Library/Application Support/Claude`; the sandbox image in `Library/Application Support/Claude/vm_bundles`. |

An app's web caches are the folders its web engine fills again as it runs:
`Cache`, `Code Cache`, `GPUCache`, `DawnGraphiteCache`, `DawnWebGPUCache`
and `GraphiteDawnCache`. Every folder goes through the same path policy as
everything else Pengki measures: a real folder inside your home folder, not
a symlink. Each belongs to one tool and one part, so nothing counts twice.

## Never touched

Settings, sign-ins, memory files, a tool's database and browser profiles:
Pengki doesn't list them, and won't clean them. History will never be
cleaned by default.
