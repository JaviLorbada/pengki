# Coding agents and AI tools

Coding agents fill a Mac quietly: the history of every session, caches, a
sandbox's disk image. Pengki's app lists what each tool it knows keeps, part
by part, with its size. It only lists them: nothing here is cleaned yet, and
the command line's report leaves them out.

| Part | What Pengki counts |
|---|---|
| History | Past sessions: their transcripts and the files they changed. |
| Caches | What the tool downloads or works out again when it needs it, update downloads included. |
| Sandbox images | The disk images of the virtual machine the tool works in. |

| Tool | Where, from your home folder |
|---|---|
| Codex | History in `.codex/sessions` and `.codex/archived_sessions`; caches in `.codex/cache`, `Library/Caches/com.openai.codex`, and the app's web caches in `Library/Application Support/Codex` and `Library/Caches/Codex/Default`. |
| Claude | Caches in `Library/Caches/com.anthropic.claudefordesktop` and `Library/Caches/com.anthropic.claudefordesktop.ShipIt`, and the web caches in `Library/Application Support/Claude`; the sandbox image in `Library/Application Support/Claude/vm_bundles`. |

Web caches are the folders an app's web engine fills again as it runs:
`Cache`, `Code Cache`, `GPUCache`, `DawnGraphiteCache`, `DawnWebGPUCache`
and `GraphiteDawnCache`.

Pengki counts only real folders inside your home folder, never a symlink.
Each belongs to one tool and one part, so nothing counts twice.

## Never touched

Pengki doesn't list settings, sign-ins, memory files, a tool's database or
browser profiles, and won't clean them. History will never be cleaned by
default.
