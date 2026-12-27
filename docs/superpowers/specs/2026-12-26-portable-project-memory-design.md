# Portable project memory for Claude Code — design

Date: 2026-12-26
Working name: `memkit` (my call; rename freely)
Status: approved and built (version 1)

## 1. Intent

Two problems, one plugin.

1. **Memory is unstructured and hidden.** Claude Code keeps each project's memory in a flat folder under `~/.claude/projects/<path-as-name>/memory/`. On a big project this becomes one long list (the `esl` project has 47 files in one folder). It is also split: a project that is a plain folder holding several git repos gets a separate hidden memory folder per repo.
2. **Projects are stuck on one device.** Memory and chats are keyed by the full folder path, so they do not follow the project to another machine. The user has moved chats from a Windows machine to a Mac by hand before.

The user wants:

- Memory that lives inside the project folder, with a clear structure, where the project's `CLAUDE.md` is only a short entry point.
- Control, per project, over how Claude files memories. This matters most on large codebases and codebases with many file formats (game development is the named example).
- A way to pack one project's memory and chats, carry the pack by hand to another device, unpack it, and **reopen old chats and carry on**.

"Sync" here means copy and paste by hand. It does not mean live sync.

## 2. Goals, non-goals, anti-goals

### Goals

- G1. Memory for a project lives at `<project>/.claude/memory/`, grouped into areas.
- G2. Each project has its own map of areas. Claude drafts the map; the user approves it.
- G3. `CLAUDE.md` at the project root is a short entry point.
- G4. One command packs a project's memory and chats into a single file. One command unpacks it on another device.
- G5. After unpacking, old chats reopen with `claude --resume` and can be continued.
- G6. Works on macOS and on Windows under Git Bash, in both directions, with a different username and folder layout on each side.
- G7. Memories can be reviewed and kept current on demand.

### Non-goals (version 1)

- Live or background sync, servers, cloud storage.
- Other AI tools. Claude Code only.
- Encrypting the pack.
- Merging two copies of the same chat that were continued separately on two devices.
- Rewriting paths inside chat text.
- Carrying rewind checkpoints (`~/.claude/file-history`) or prompt history (`~/.claude/history.jsonl`).
- The user-level (global) memory and `~/.claude/CLAUDE.md`. This is per project only.
- Scanning the pack for secrets.

### Anti-goals (would make it a failure even if it works)

- Overwriting a memory or a chat without a backup and without telling the user.
- Changing a shared `.gitignore`, or causing memory to be committed into a team repo.
- Leaving Claude Code's own memory broken if the plugin is removed. Memory must stay plain markdown that built-in memory can still read and write.
- Blocking work in order to file a memory.

## 3. Constraints and facts

Checked on the user's Mac (Claude Code 2.1.358) and against the Claude Code memory docs.

- Chats are stored at `~/.claude/projects/<name>/<session-id>.jsonl`. Some chats also have a side folder `~/.claude/projects/<name>/<session-id>/` (subagent logs).
- `<name>` is the full path of the folder Claude was started in, with every character that is not a letter or digit replaced by `-`. Confirmed on macOS: `/private/tmp/.../other-device/proj` became `-private-tmp-...-other-device-proj`. Not confirmed on Windows.
- The setting `autoMemoryDirectory` moves memory. It must be an absolute path or start with `~/`. Relative paths are not accepted. It can be set in a project's `.claude/settings.local.json`.
- At session start Claude Code loads the first 200 lines or 25 KB of `MEMORY.md` from the memory folder. Other files in the folder are read on demand.
- Claude Code adds fields to a memory file's frontmatter after it is written (`node_type`, `originSessionId`, `modified`). So frontmatter is not fully under our control, but a "last changed" time is free.
- A session started in a child folder does **not** pick up the parent folder's `.claude/settings.local.json`. Without its own pointer, a child git repo uses its own hidden memory folder.
- Chat records contain the account id, the organisation id, and anything pasted into the chat. A pack is private data.
- Two of the user's real projects (`~/bp/esl`, `~/dev/viibe`) are plain folders that each hold several git repos. The project root is not itself a repo.
- Claude Code deletes chats older than the `cleanupPeriodDays` setting (default 30 days; the user's Mac has 365). Memory files are not swept. An imported old chat that keeps its original file time can therefore be deleted on a device with a short period.

### Results of the throwaway test

Proven:

- An old chat copied byte-for-byte into a different project folder reopened with `claude -p --resume <id>`, recalled its history, and continued in the same file. The old path stamps were left as they were; new records got the new path. The chat had been written by an older version (2.1.301). **No rewriting of chat files is needed.**
- With `autoMemoryDirectory` pointing at `<project>/.claude/memory/`, the index loaded from there.
- Claude followed the chain index → area index → memory file and found a planted fact.
- Asked to save a new memory, Claude read `map.md`, put the file in the right area folder, added a line to that area's index, left the top index alone, and wrote nothing to the old hidden folder. This was on Haiku, the weakest model.
- A child git repo given its own pointer loaded the workspace memory index.

Not proven:

- (Both items that stood here were settled by the gate check below.)
- Nothing was tested on Windows.
- Only resume by session id was tested, not the interactive chat picker.
- Only older-to-newer Claude Code versions were tested.

### Results of the gate check (run during the build, on a trusted folder)

A workspace folder with one child git repo, memory at the workspace level, a pointer in the child repo's `settings.local.json`. Sessions run on Haiku. The first test's two open items were caused by its folder never having passed the trust prompt.

| Check | Result |
|---|---|
| A session started in the child repo reads project memory (index → area index → memory file) | yes |
| A session started in the child repo saves a new memory into the right area and updates that area's index | yes |
| The child repo needs the memory folder added to its allowed folders | no, for the file tools (Read, Write, Edit) |
| The workspace `CLAUDE.md` loads in a session started in the child repo | yes |
| A rule file tied to a file pattern loads when a matching file is read | yes, from the workspace root and from the child repo |

One limit seen: in the child repo, shell commands that reach into the workspace memory folder (`cd`, `ls`) were refused because the folder is outside the working directory. The file tools were not affected. Whether this affects a skill running the script against the memory folder from a child repo is checked during the command trials.

Trust is inherited: a plain folder under an already trusted folder shows no prompt; a git repo inside it shows its own.

## 4. Approaches

Three ways were considered.

1. **Plugin that rides on built-in memory (chosen).** Claude Code's own memory keeps doing the writing and loading. The plugin points it at the project folder and steers it with a map and indexes. The plugin adds commands and one script. Least code. The risk is that it relies on Claude Code's memory behaviour staying as it is.
2. **Own memory system with built-in memory turned off.** The plugin would inject and write everything itself. Full control, and it could serve other AI tools later. Far more to build and keep working, and it throws away what the test showed already works.
3. **A loose skill and a script, no plugin.** Simplest to make. It would have to be copied by hand to every device and has no clean way to update.

The user picked 1. The test proved its two risky parts (chat reopen, and filing by map).

## 5. Design

### 5.1 What "project" means

The **project root** is the folder the user names when running setup. The home folder, or a folder above it, can never be a project root: every chat on the device would count as its chats. The script refuses it (export, import and making the memory folder), and every command says so and asks for the project folder or ends.

- If it is a plain folder holding git repos (a workspace), memory is at the workspace level and covers every repo inside. This is the main case and the user's choice.
- If it is a single git repo, memory is in that repo and is kept out of git (section 5.4).

The **child repos** of a project are the git repos found inside the project root. Depth to search is left to the builder; two levels covers the user's real projects.

### 5.2 Layout

```
<project>/
  CLAUDE.md                  short entry point
  .claude/
    settings.local.json      holds autoMemoryDirectory for this device
    memory/
      MEMORY.md              header + list of areas. No memory lines.
      map.md                 the control file for this project
      working-rules/         how the user wants work done here
        INDEX.md
        <memory>.md
      <area>/                one folder per area in the map
        INDEX.md
        <memory>.md
      unsorted/              memories that fit no area yet
        INDEX.md
      archive/               retired memories. Not listed in any index.
```

Same in every project: this layout, the header text of `MEMORY.md`, the areas `working-rules/`, `unsorted/` and `archive/`, and the format of `map.md`.

Different per project: the other areas. For `esl` they would be topics such as `promo`, `adaptor`, `pipeline`. For a game they would be formats such as `shaders`, `levels`, `art-pipeline`.

### 5.3 The files

**`MEMORY.md`** is the only file loaded at every session start, so it carries the rules. It has a fixed header written by the plugin, then one line per area. The header says, in plain words:

- memories are filed by area; read `map.md` before saving one;
- save each memory as one file in its area folder and add one line to that area's `INDEX.md`;
- do not add memory lines to this file;
- when starting work in an area, read that area's `INDEX.md`;
- if a memory fits no area, save it under `unsorted/` and ask the user about a new area when it does not interrupt the task.

It must stay well under 200 lines and 25 KB.

**`map.md`** lists, for each area: its name, what belongs in it, and which file patterns or topics mean "you are working in this area". It also states the two rules for dated memories (below).

**Area `INDEX.md`** has an optional short section at the top, "Always for this area", for standing notes moved out of a long `CLAUDE.md`. Below that, one line per memory: link and a one-line hook.

**Memory files** keep the built-in format (frontmatter with `name`, `description`, `metadata.type`, then the body). A memory about an event that will go stale (a cutover, an outage, a site being offline) carries a line in the body: `**Review by:** YYYY-MM-DD`. It is in the body, not the frontmatter, because Claude Code rewrites frontmatter.

**`CLAUDE.md`** at the project root keeps only: what the project is, the commands needed to work in it, hard rules that apply everywhere, the list of areas, and a pointer to `.claude/memory/MEMORY.md`.

### 5.4 Pointers and keeping memory out of git

`autoMemoryDirectory` needs an absolute path, and that path differs per device. So it is written per device, never carried between devices, in the form the operating system's own programs read (`find-root` prints it as `memory_setting`: on Windows under Git Bash `C:/Users/...`, not `/c/Users/...`; on macOS the plain path). The user's yes at setup's first question covers each `settings.local.json` listed there to be created or to get this one key:

- in `<project>/.claude/settings.local.json`;
- in `<child repo>/.claude/settings.local.json` for every child repo, pointing at the same project memory folder.

These files may already exist with other settings in them (the `esl` one does). The key is **added**; the file is never replaced.

For every git repo touched (a child repo, or the project root when it is itself a repo), make sure `.claude/settings.local.json` — and `.claude/memory/` when memory is inside that repo — is ignored by adding lines to that repo's `.git/info/exclude`. When the project root is a folder inside a larger git repo, the lines go into that larger repo's exclude file, with the project's path from the repo top in front of each line, so they match. The shared `.gitignore` is not touched. If the path is already ignored, nothing is added.

If the user has `permissions.blockReadsOutsideWorkingDirectories` turned on, a child repo's pointer to a folder outside the repo will not be honoured. Setup should detect this and say so.

**Child repo access is the first thing to prove in the build.** Before anything else is built on it, check on a real, trusted project that a session started in a child repo can read and write area files in the project memory folder. If it cannot:

1. setup offers to add the project memory folder to that child repo's allowed folders (`permissions.additionalDirectories`) in its `settings.local.json`, showing the exact key and value and what it grants, and adds it only on a clear yes. This is local to the device and covers only the memory folder;
2. if that is not enough either, setup says so plainly and tells the user that memory works only for sessions started at the project root. It does not fall back to per-repo memory.

Sessions started in a subfolder that is not a git repo get no pointer and keep using their own hidden folder. That is a known limit for version 1. Setup accepts extra subfolders to point, when the user names them.

### 5.4a Per-device record

`<project>/.claude/memkit.local` is a small plain-text file the plugin keeps on each device. It is never packed and is git-excluded like the pointers. It records:

- a project id (also stored in the memory folder, so it travels) — used to check that a pack belongs to this project;
- the hidden chat folders that import put chats into on this device, each with its group (its path relative to the project root) and the mark `imported`. Such a folder always counts as the project's (5.5, export). No other line makes a folder count: every other folder is judged afresh from its chats each time;
- each chat that import wrote into a chat folder on this device (added or replaced), by session id. Export counts such a chat as the project's own whatever its path stamps say, so imported chats keep travelling even when the other device kept the project at a path whose folder name looks the same as this one's;
- which old memory files, in which hidden folders, have already been sorted into the project memory. This is tracked per file, not per folder: on a device where Claude Code is not using the project memory folder (5.8), new memories keep arriving in a hidden folder that was already handled, and they must still be picked up.
- the date each memory was last reviewed on this device (by file name, so a move to another area keeps it), which `/memkit:review` uses to move on to memories not looked at for longest. It is kept here, not in the memory file, so a review does not make the file differ from its copy on another device.

It exists because chats that arrive by import keep the other device's path stamps, so stamps alone cannot say they belong here.

### 5.5 Commands

The plugin is called `memkit` and gives four user-run commands. Each is a skill in the plugin. Claude does the parts that need judgement; a shell script does the bulk copying.

**`/memkit:setup`** — run once per project per device.

1. Work out the project root and its child repos, and have the user confirm them. All four commands find the root by one rule (the script's `find-root`), applied only to the folder the session was started in: if its `.claude/settings.local.json` points `autoMemoryDirectory` (an absolute path) at an existing `<root>/.claude/memory`, the root is `<root>`, unless that is the home folder or a folder above it; otherwise it is the start folder. The pointer is not read at all when the start folder is the home folder or above. `find-root` prints six lines: `root`, `start`, `source` (pointer or start), `start_in_root`, `root_is_home` and `memory_setting`. Paths come out in plain full form, so the root and the start folder compare equal when they are the same folder; the commands compare the `root` and `start` lines. When `root_is_home=yes`, setup and review ask for the project folder, and export and import end the run. When they differ there are two cases. If the start folder is inside the root (a session started in a child repo or a subfolder), the command says so and works on the whole project at the root after a clear yes; the start folder is not offered as a project of its own (import, which must run from the root, asks for a session there instead). If it is not inside (a project folder copied or moved on the same device, whose setting still names the original), the command names both folders and lets the user say which is the project. A folder the user names (setup's argument, or an answer to setup's or review's root question) is used as named, never through the pointer rule (`find-root <folder> --named`). The same question lists every `settings.local.json` that step 4 will create or add the pointer to, so its yes covers them.
2. Add the git exclude lines (5.4) before anything is written.
3. Make the memory folder skeleton (the script does this, so it needs no permission prompt per file).
4. Write the pointers for this device (5.4).
5. Check whether this session is using the project memory folder. Claude Code asks before every write under a `.claude/` folder, except inside the folder that was the session's `autoMemoryDirectory` when the session started; a pointer written during a session does not help that session. So:
   - the session is using it: carry on;
   - it is not, and the pointer for the start folder was not there when the session started: write the per-device record and end the run. The user starts a new session in the root and runs setup again, which then does the steps below without a prompt per file. On a new project, setup is therefore two short runs;
   - it is not, although the pointer was already there: Claude Code on this device ignores the setting (5.8, "Chats plus read-only memory"). Say once that each file memkit writes under `.claude/` will ask permission, and carry on.
   - it is not, because the user chose to keep another `autoMemoryDirectory` in the start folder's settings: the same warning, and carry on. The level for that folder is "Chats plus read-only memory", for that reason, not because the device ignores the setting.
6. If `.claude/memory/map.md` does not exist yet: scan the project (folders, file types), read existing memories from the hidden folders that belong to this project, and propose a `map.md`. The user edits or approves.
7. Sort in old memories. This runs whenever this device has old memory files for the project that the per-device record does not list as done — whether or not `map.md` already existed. Old memories are **copied** into the areas, never moved; the hidden folder stays untouched as the backup, and each file is listed as done once handled (including one the user chooses not to bring in). A memory whose file name already exists in the project memory is handled by the import rule for same-name files (below). If the old memories do not fit the existing map, Claude proposes map changes first.
8. If `CLAUDE.md` is long, propose a shorter one and show where each moved part would go (an area's "Always for this area" section). Change it only when the user approves the diff. `CLAUDE.md` files inside child repos are not changed.
9. Write the per-device record (5.4a).
10. Report the level (5.8) and what was done.

So on a second device that already has its own hidden memories, running import and then setup (or setup alone after copying the project folder) brings those memories in too. A run on a project that is already set up does nothing it has done before.

The commands read the plugin's own files (the map template, another command's instructions) and the user settings they need (`cleanupPeriodDays`, `blockReadsOutsideWorkingDirectories`) through the script (`show`, `user-setting`), because Claude Code asks before a session reads a file outside the project. Import still reads and edits the user `settings.json` itself when the user says yes to raising `cleanupPeriodDays`; that prompt is wanted.

**`/memkit:review`** — run when the user wants.

- Lists memories to look at, soonest first: past their `Review by` date first, then the ones not looked at for longest — the later of the memory's `modified` date and the date it was last reviewed on this device.
- For each, Claude checks it against the current code and files and proposes keep, update, or archive. The user approves.
- Archive means move to `archive/` and remove the index line. Nothing is deleted.
- Also repairs drift: memory lines that ended up in `MEMORY.md`, memory files with no index line, and index lines with no file. It lists the planned repairs (the file, and the line to add or remove) and makes them only on one clear yes; otherwise they are skipped and the report says so. A link with a `#part` or a title still counts as a memory's line, and a link with a scheme (`mailto:`, `https:`) or to anything but a relative `.md` path is never called dead. Anything waiting in `unsorted/` is proposed for filing, one answer each.

Apart from review, Claude fixes a memory on the spot when it uses one and finds it wrong. That is built-in behaviour and the `MEMORY.md` header restates it.

**`/memkit:export`** — makes one pack file for the project.

- Contents: the memory folder, the project root `CLAUDE.md`, all chats started in the project root or a folder inside it (its child repos included) with their side folders, and a manifest. Chats started in some other folder that also worked in the project go in only if the user says so (below).
- Chats are grouped in the pack by the path of their folder **relative to the project root** (`.` for the root, `bp-ropi-esl-adaptor` for a child), never by absolute path.
- The manifest records: pack format version, export date, source system, source project path, the project id, and the Claude Code version and account id read from the newest packed chat. The groups are folders in the pack, each with a `group.txt`; there is no list of groups with chat counts.
- The pack holds nothing else from `.claude/`: not the per-device record, the backups, `settings.local.json` or stray files.
- Which hidden chat folders and chats belong to the project. Claude Code keeps one hidden folder per folder a session was *started* in, and each chat in it carries a path stamp (`cwd`) for every folder the session worked in; the **first** stamp is the folder it was started in. A stamp is always an absolute path: a `cwd` field holding a relative path (`src`, `.`, `..`) or nothing comes from a tool's input and is not a stamp. "Inside the project" means the project root or a path under it (a path that only starts with the same characters, such as `/a/ws2` for `/a/ws`, is not inside). When the stamped folder exists on this device, the file system also has its say: if it, or a folder above it, is the same folder as the root, it is inside. That covers the same folder typed in another letter case on Mac and Windows, and a root reached through a symlink. A stamped folder that does not exist here is judged by the path alone. A session started through a symlink that points at a folder inside the project (not at the root itself) is judged as started outside it. A folder's name is never used to decide whether it belongs.
  - `all` folder: some chat in it was started inside the project (its first stamp is inside), or import recorded the folder (5.4a), or the user names it (below). This catches chats started in subfolders, and folders that hold only imported chats that were never continued here.
  - `part` folder: none of that, but some chat in it carries a stamp inside the project, so its sessions were started somewhere else (often the home folder) and some of them worked in the project. Only the chats that themselves carry a stamp inside the project count, and only if the user says so: such a chat can also hold work on other projects, and the folder's other chats are about other things. Export says how many there are and from which start folders, and leaves them out unless the user agrees. With the user's yes, those chats (with their side folders) go into the folder's group; nothing else in the folder is packed or counted.
  - Each chat in an `all` folder is sorted by four rules, in order. (1) Import recorded it (5.4a): **own**, whatever its stamps say (an imported chat carrying the other device's paths). (2) Its first stamp is inside the project: **own**. (3) Its first stamp is outside the project: never own, whatever the folder's name. If it also carries a stamp inside the project it is **started elsewhere** and handled like a `part` chat; if not, it is **foreign**: never packed. (4) It has no stamp: **own**, unless the folder holds a chat that fell under rule 3; then it is foreign too, because nobody can tell whose it is. Rule 3 catches chats copied into the folder by hand and chats from a look-alike start folder: the folder name drops every character that is not a letter or a digit, and Mac and Windows ignore letter case, so two start folders can share one hidden folder (`ws/b` inside the project, `ws-b` or `WS-b` outside it). The folder's name only picks the group a chat goes in; it never decides what is packed.
  - Export reports two counts that never overlap: chats started elsewhere that worked in the project (`part` chats, and rule-3 chats with an inside stamp), whether or not they were packed, and foreign chats left out.
  - Old memories (5.5, setup) are read from `all` folders only, and not from an `all` folder that holds a rule-3 chat (`shared`): its memories may belong to another folder, so setup tells the user and leaves them alone.
- The user can name extra hidden folders to include (for example chats from a folder that has since been moved). Every chat in a named folder is packed, foreign ones included: naming it is the user's choice. They go into the root group unless the user names another group.
- Default is all chats that belong, as above. An option limits it to chats changed since a date.
- The pack is a `.tar.gz` written to a place the user chooses, default the project root's parent folder. Export asks before it puts the pack inside the project, or inside a git work tree (export prints `pack_in_git`), where it could be committed by accident. File times are kept, so "most recent chat" order survives.
- Before finishing, print a clear warning that the pack holds account ids and everything pasted into those chats, and is for the user's own devices only.

**`/memkit:import <pack>`** — run inside a Claude session started in the project root on the destination device.

0. Confirm the root (the same rule as setup), then run the git exclude step from setup (5.4) before anything is written. A pack whose members include an absolute path or a `..` part, or a symbolic link, is refused before anything is unpacked.
1. Read the manifest. Stop if the pack's project id differs from this project's, unless the user confirms. Warn if this device's Claude Code is older than the one that made the pack. Warn if the pack was made under a different Claude account than the one signed in here.
2. Memory:
   - if the project has no memory folder, unpack it;
   - if it has one, back it up first, then go file by file. **A memory's file name is its identity, wherever it sits**: look for the same file name in every area and in `archive/`.
     - Not found anywhere: copy it in, into the area it came from.
     - Found with the same content: skip. Its local place wins, so a memory archived or moved to another area here stays archived or moved.
     - Found with different content: keep the local one and place the incoming one beside it as `<name>.incoming.md`. Claude then proposes a merge for each such pair, using the `modified` times to say which is newer; the user approves. After the merge the set-aside copy is moved into the backups folder. It is not deleted. When the import session is not using the project memory folder (a fresh device: the pointers are written later in the import), each merged file would ask permission, so the user may instead leave the copies for `/memkit:review` in a new session.
   - indexes and `map.md` are merged by Claude and shown to the user, not copied over.
   This rule is what makes repeated trips in both directions safe without keeping a record of the last transfer. Nothing is ever deleted (retired memories go to `archive/`), so an archived memory cannot come back as "new".
3. `CLAUDE.md`: if missing, unpack it; if present and different, set the incoming one aside, show the diff and ask. A set-aside copy is never written over: the first is `CLAUDE.md.incoming`; if that is still there and differs, the next is `CLAUDE.md.2.incoming`, then `.3.`, and so on. Import prints the name it used.
4. Chats: for each group, work out the destination hidden folder (below) and copy in every chat and side folder that is not already there. If a chat with the same id exists and is identical, skip it. If one is a longer copy of the other, keep the longer (back up the shorter). If they differ in any other way, keep the local one, leave the incoming one in a `conflicts` folder next to the pack, and report it.
   - If a group's folder does not exist inside the project root on this device (the child repo is missing or named differently), ask the user: map it to another folder, import it anyway under the same relative path, or skip it.
   - Add every destination folder to the per-device record, marked `imported`.
   - Read this device's `cleanupPeriodDays`. If the pack holds chats older than that, say how many and that Claude Code may delete them, and offer the choice: raise the setting, or leave it. Do not change the setting without the user's yes.
5. Run the pointer step from setup (5.4), covered by the yes at the first question.
6. Report: chats added, skipped, conflicts, memories added and merged, and how to reopen (`claude --resume`).

**Working out the destination hidden folder.** Do not rebuild the name from the path by rule alone, because the rule is unconfirmed on Windows. The import runs inside a live session, and that session's own chat file already sits in the correct hidden folder for the project root. Find it by the current session id (the skill passes `${CLAUDE_SESSION_ID}`). That session must have been started in the project root (its chat's first stamp is the root); if not, import stops before writing anything and asks the user to start Claude Code in the root. A child group's folder is that name plus `-` plus the child's relative path with non-alphanumerics turned into `-`. Create it if it does not exist. Run by hand with no session id (script only), import looks for the one hidden folder that holds a chat started in the root; with none, it falls back to the name rebuilt from the path; with several, it uses the one with the rebuilt name, else stops and names them.

### 5.6 The script

One shell script does packing and unpacking. It must run under macOS zsh/bash and Windows Git Bash using only tools both have (`tar`, `cp`, `grep`, `find` and the like). No Python or Node. It honours `CLAUDE_CONFIG_DIR` if set. Hidden folder names start with `-`, so every path passed to a tool must be written so it cannot be read as an option.

Discovery prints one row per hidden folder: group, folder name, and `all` or `part` (5.5, export). A separate command counts, per folder, the chats started outside the project that carry a stamp inside it (every such chat in a `part` folder, and in an `all` folder the chats whose first stamp is outside the project but that carry such a stamp), so the export command can ask before packing them. Export packs them only when given an option for it, always reports how many there were and whether they went in, and reports the foreign chats it left out. One function sorts the chats of a folder into own, started elsewhere and foreign; export, the count command and setup's old-memory step all use it, and it reads and compares stamps with the same code as discovery. Two names for one folder on disk (letter case on Mac and Windows) give one row, and import records the folder under its name as spelt on disk.

The script does only mechanical work: find, copy, pack, unpack, compare. Editing JSON settings files, drafting maps, and merging memories are done by Claude through the commands, not by the script.

### 5.7 Installing

The plugin lives in its own git repo with the standard plugin files, and is installed on each device from that repo or from a local copy of the folder. A locked-down work laptop may only allow the local-folder route; both must work.

### 5.8 Working on a restricted device

The user's answer: both devices sign in to the same Claude account. The Windows machine may or may not be managed by a company policy, so the plugin must be flexible. It must not assume it can do everything, and must not fail as a whole when one part is blocked.

Three levels. Each device lands on the highest one it allows; setup and import find out which and say so.

| Level | What the device allows | What works |
|---|---|---|
| Full | plugin installs, memory setting is honoured | everything in this design |
| Chats plus read-only memory | plugin installs, memory setting is blocked or ignored | chats pack, unpack and reopen. The memory folder still travels and sits in the project. `CLAUDE.md` points at it, so Claude can read it on demand. New memories go to the hidden folder as before; setup's sort-in step brings them across later, on this device or after the next trip. |
| Script only | plugin cannot be installed | the script is run by hand from the shell, with no Claude session. Chats pack, unpack and reopen. Memory files are copied; same-name files that differ are set aside as `.incoming.md` for a later merge on a device that has the plugin. |

What this asks of the build:

- **The script must work by itself.** Everything mechanical about chats and memory files is in the script and can be run without Claude. The commands call the same script and add the judgement steps on top.
- **Finding the destination folder without a live session.** In script-only mode there is no session id. The script rebuilds the hidden folder name by the rule and uses it only if that folder already exists. If it does not, it tells the user to start Claude once in the project folder and run the script again. It does not guess.
- **How to tell whether the memory setting is honoured.** After setup writes the pointer, the next session's context states which memory folder it was told to use. Setup, when re-run, compares that with the project memory folder and reports the level. (In the test, Claude could state this path reliably.)
- A blocked or missing part is reported in plain words with what still works. It is never a silent skip.

## 6. Testing

- The script: automated tests using made-up chat and memory fixtures. Cover: round trip to a different path; child groups; folder names starting with `-`; chat with a side folder; same-id chat that is identical, longer, and different; existing memory folder; file times kept.
- The commands: tried by hand on a scratch project, then on one real project with the old hidden folders kept as backup.
- Recheck the two open test items on a real, trusted project during the build: (a) a session started in a child repo can open area files in the project memory folder; (b) whether file-pattern rules load. The design does not depend on (b). If (b) works, it may be added later as an extra trigger for reading an area index.
- Windows: the user runs export and import under Git Bash on the Windows machine. This cannot be tested from the Mac.
- Each of the three levels in 5.8 is tried on the Mac by blocking the part in question (plugin not installed; memory setting removed).
- Reopening a chat under a different Claude account is unproven and not needed: both devices use the same account. Import still warns if the accounts differ.

### Results of the command trials on the Mac (2026-12-27)

Run on made-up scratch projects, in unattended sessions with the questions answered by the builder, and every result checked on disk. Claude Code 2.1.358, `/bin/bash` 3.2.57.

| Trial | Result |
|---|---|
| Export | Found the one chat started in the home folder that had worked in the project, stopped and asked; on "no" the pack held only the project's own chats and memory. |
| Import into a fresh folder | Chats, memories and `CLAUDE.md` added; imported chats byte-identical to the source; the record lists each imported chat. |
| Reopen an imported chat | `claude --resume <id>` from the new folder works. Same chat id, the file is continued in place, and its first `cwd` entry stays the folder it was first started in. |
| Return trip | Export from the second folder packs the imported and resumed chats; import back replaces the shorter copy with the longer one and keeps the shorter one in the backups folder, byte-identical. |
| Setup, two runs | Stops when the pointer files cannot be written and says what to create; with the pointers in place it drafts the map, waits, sorts old memories in (hidden originals byte-identical), shows the `CLAUDE.md` change, waits, backs up, writes. No `.gitignore` touched. |
| Review from a child repo | Says the session was started inside the project and waits; an overdue memory is moved to `archive/` on a yes, never deleted; kept memories are recorded as reviewed. |
| Level | With the project's memory setting ignored, setup reports `Chats plus read-only memory`. |

Not covered by these trials: a session with a person answering the permission prompts (an unattended session refuses every write to a `.claude/settings.local.json`, so those three files were created by hand); a real project; Windows and Git Bash (only bash 3.2 exists on the Mac, so nothing has run on a newer bash or on GNU tools).

## 7. Calls I made (not decided by the user)

- The working name `memkit` and the four command names.
- The three fixed areas `working-rules/`, `unsorted/`, `archive/`.
- `Review by` as a line in the body rather than in the frontmatter.
- The pack includes the memory folder and the root `CLAUDE.md`, not only chats, so a fresh `git clone` on the other device still gets them.
- No encryption; a warning instead.
- Chats that differ on both sides are never merged or overwritten; the incoming copy is set aside and reported.
- Memory conflicts on import are kept side by side and merged by Claude with approval.
- The old hidden memory folders are kept as the backup after setup, not deleted.
- `CLAUDE.md` is only ever changed through a diff the user approves; child repo `CLAUDE.md` files are left alone.
- Shell only for the script.
- Import finds the destination folder from the live session rather than by rebuilding the name.

Added after the reviewer's read:

- A per-device record file (5.4a), so chats that arrived by import are still found by the next export.
- If a child repo session cannot reach the memory folder, setup adds that one folder to the child repo's allowed folders on this device. No fallback to per-repo memory.
- Setup sorts in old hidden memories on every device that has them, by copying, not moving.
- A memory's file name is its identity across areas and the archive. This is what lets packs go back and forth many times.
- When a child folder is missing on the destination, import asks rather than guesses.
- Import warns about the chat clean-up period and never changes that setting by itself.
- Sessions started in a subfolder that is not a git repo are a known limit.
- How "be flexible" is met: the three levels in 5.8, and a script that works without Claude.

## 8. Left to the builder

- Exact wording of the `MEMORY.md` header and the `map.md` format, as long as the behaviour in 5.3 holds on the weakest model.
- How deep to search for child repos.
- Where backups are stored and how they are named.
- Test tooling for the shell script.
- Internal layout of the pack file and of the plugin repo.
- Whether export and import are one script with two modes or two scripts.
