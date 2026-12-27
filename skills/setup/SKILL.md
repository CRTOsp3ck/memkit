---
name: setup
description: Set up structured, in-project memory for this project on this device.
argument-hint: [project-root]
disable-model-invocation: true
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" *)
---

# memkit setup

This sets up the project's memory in `<root>/.claude/memory/`, filed by area, copies old memories into it, and points Claude Code on this device at it. Follow the steps in order. Where a step says **STOP**, end your turn and wait for the user's answer.

Tell the user at the start: Claude Code will ask them to allow memkit's script commands, reading the old memory files, and writing the settings files. Those prompts are expected. On a project that is not yet set up on this device, setup takes two short runs with a new session between them; step 5 says when.

## Names used below

- `<start>`: the `start` value that `find-root` prints in step 1.1, run on `${CLAUDE_PROJECT_DIR}`: the folder this session started in, in full form.
- `<root>`: the project root (step 1), as an absolute path with no trailing slash.
- **the step 1 lines**: the six lines of the `find-root` run that gave `<root>` (step 1 says which run that is).
- `<memory>`: `<root>/.claude/memory`.
- `<setting>`: the `memory_setting` value of the step 1 lines: the full path of `<memory>` in the form Claude Code on this system reads (on Windows, `C:/Users/...`; on macOS and Linux, the same as `<memory>`). It is the value written as `autoMemoryDirectory`.
- `<projects>`: what `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" projects-dir` prints. Claude Code's hidden folders are inside it. Old memories for a hidden folder `<hidden>` are the `.md` files in `<projects>/<hidden>/memory/` (a flat folder; list it with the Glob tool; its `MEMORY.md` is an index, not a memory).
- `<config>`: the folder that holds `<projects>`. User settings are in `<config>/settings.json`.

## Rules for the whole run

- Run every script command exactly as written here, one command per Bash call: no `cd`, no pipes, no `&&`. Always quote paths.
- Inside `<memory>`, use only the script and the Read, Write and Edit tools. No other shell commands there (`ls`, `cat`, `cp`, `mkdir`, `rm`).
- If a script command is refused, stop and tell the user to start a new Claude session at `<root>` and run `/memkit:setup` there.
- Before changing any file that already exists, run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" backup "<root>" "<absolute path of the file>"`. It prints `backup`, a tab, and where the copy is. If it fails, do not change the file: stop and tell the user. Only two cases need no backup: adding lines to an `INDEX.md`, and a file this run created.
- Never Write over an existing file in `<memory>`. Write only creates new files there. An existing memory is changed only with Edit, after the user approves.
- Edit JSON only with Read then Edit (or Write when the file does not exist). Never replace a `settings.local.json`: add the key and keep every other key as it was. If a file is not valid JSON, do not touch it; tell the user.

**Never:**

- delete, move or change anything under `<projects>` (you only read it);
- change a `CLAUDE.md` inside a child repo;
- create, change or delete any `.gitignore`;
- change the root `CLAUDE.md` without a diff the user has approved;
- change `<config>/settings.json` or any other user setting;
- delete any file. A set-aside `.incoming.md` copy is moved away with `resolve-incoming` (step 7), never deleted.

## 1. Project root and child repos

1. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" find-root "${CLAUDE_PROJECT_DIR}"`. It prints six lines: `root=<path>`, `start=<path>` (this session's start folder), `source=pointer` or `source=start`, `start_in_root=yes` or `start_in_root=no` (whether the start folder is the root or inside it), `root_is_home=yes` or `root_is_home=no` (whether the root is the home folder or a folder above it), and `memory_setting=<path>` (see `<setting>`). `<start>` is its `start` value. The argument given to this command (it may be empty) is "$ARGUMENTS".
   - **No argument:** these are the step 1 lines, and `<root>` is their `root` value.
   - **An argument:** it names the root outright, and is used as named. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" find-root "<argument>" --named` (for a relative path, `"<start>/<argument>"`). With `--named`, the folder itself is the root. Its lines are the step 1 lines, and `<root>` is their `root` value. If it exits 2, tell the user that this is not a folder, ask them for the project root, and wait at the STOP below with nothing else done.
   - **The step 1 lines say `root_is_home=yes`:** tell the user, in one sentence, that the home folder cannot be a project, because every chat on this device would count as its chats. Ask them to name the project folder, and wait at the STOP below with nothing else done.
2. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" projects-dir` to learn `<projects>`. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" child-repos "<root>"`. It prints one path per line, relative to `<root>`. A line `.` means `<root>` is a git repo, or a folder inside a larger git repo; every other line is a child repo.
3. Tell the user: the root, whether it is a git repo (or inside one), and the child repos. Only while the step 1 lines are those of the first `find-root` run (no argument), add by those lines:
   - the `root` and `start` values are the same: nothing more.
   - they differ, and `start_in_root=yes`: say "This session was started in `<start>`, a folder inside the project at `<root>`; setup works on the whole project at `<root>`."
   - they differ, and `start_in_root=no`: say "This session was started in `<start>`; its settings name the memory of the project at `<root>`." Ask which folder is the project: `<root>`, or `<start>`.

   If `<root>` and `<start>` differ (compare the two values as `find-root` printed them), add that setup works best from a session started at `<root>`, and offer to stop so they can do that.

   Then list the settings files step 4 will write, so the user's yes covers them: `.claude/settings.local.json` in `<root>` and in each child repo other than `.`. Read each one first (do not change it) and mark it:
   - `will be created`, holding only `"autoMemoryDirectory": "<setting>"`;
   - `will get one key added, backed up first`: the key `"autoMemoryDirectory": "<setting>"`, every other key kept;
   - `already set, left as it is` (it holds that key with exactly that value);
   - `holds another value; step 4 will ask you` (show the value).

   Add that each extra subfolder they name below gets the same in its `.claude/settings.local.json`, and that naming it is their yes for that file. Ask:
   - Is this the right root and the right set of repos, and may setup write these settings files?
   - Do you start Claude in any other subfolder that should use this memory?

> **STOP.** Change nothing until the user answers. Then:
> - a clear yes to `<root>` (its repos and the settings files listed), only when `root_is_home=no`: go on with step 2;
> - only when you asked which folder is the project, `<start>`: run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" find-root "<start>" --named`. Its lines are the step 1 lines from here on, and `<root>` is their `root` value. Start again at step 1.2;
> - another folder named as the root: it is used as named. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" find-root "<folder>" --named` (for a relative path, `"<start>/<folder>"`). If it exits 2, tell the user it is not a folder and ask again, at this STOP. If it prints `root_is_home=yes`, tell the user the home folder cannot be a project and ask again, at this STOP. Otherwise its lines are the step 1 lines from here on, and `<root>` is their `root` value; start again at step 1.2;
> - anything else, or no clear answer: end the run; nothing was changed.

## 2. Keep memkit files out of git

Do this before anything is created or changed. It is safe to run again, and works before the files exist.

1. For each child repo other than `.`, run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" git-exclude "<root>/<repo>" .claude/settings.local.json`.
2. If `child-repos` printed `.`, run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" git-exclude "<root>" .claude/settings.local.json .claude/memory/ .claude/memkit.local .claude/memkit-backups/`.

## 3. Memory folder

1. Only if `<start>` is a child repo or inside one: Read `<memory>/MEMORY.md` with the Read tool. If it reads, or the file does not exist, go on with step 3.2. If permission is refused, Read `<root>/<repo>/.claude/settings.local.json` for the child repo `<repo>` that holds `<start>`, then:
   - its `permissions.additionalDirectories` already lists `<setting>` (or `<memory>`): tell the user plainly: on this device, project memory works only for sessions started at the project root. Never fall back to memory per repo. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" git-exclude "<root>/<repo>" .claude/settings.local.json`, then end the run.
   - otherwise: show the user the exact change. In `<root>/<repo>/.claude/settings.local.json` (created if it does not exist, backed up first if it does), the key `permissions.additionalDirectories` gets one entry, `"<setting>"`; `permissions` or the list is created if missing, and every existing key and entry stays. Say what it grants: Claude Code sessions started in `<repo>` on this device may read and write files in the project memory folder, `<memory>`, and nothing more. Ask for a clear yes to add it.

> **STOP** (only if you showed the `permissions.additionalDirectories` change). On a clear yes: if the file exists, run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" backup "<root>" "<root>/<repo>/.claude/settings.local.json"` (if it fails, add nothing), then add the entry (Edit, or Write when the file does not exist); tell the user it was added and ask them to start a new session and run `/memkit:setup` again (best at `<root>`). On anything else: add nothing, and tell the user that it was not added, so sessions started in `<repo>` will not see the project memory on this device; setup can be run from a session started at `<root>`. In both cases, run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" git-exclude "<root>/<repo>" .claude/settings.local.json`, then end the run, listing every file created or changed and every backup made.

2. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" memory-find "<memory>" map.md`. If no line it prints is exactly `map.md`, there is no map yet: run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" init-memory "<root>"`. It makes the folder skeleton and leaves anything already there as it is.

## 4. Pointers

The pointer is the key `"autoMemoryDirectory": "<setting>"`: exactly the `memory_setting` value, the full path of `<memory>` in the form Claude Code on this system reads. The user's yes at the step 1 STOP (in `/memkit:import`, at its step 1 STOP) covers creating each settings file listed there, or named there as an extra subfolder, and adding this one key to it; a file that was not listed or named is not touched. Before changing anything, note what `<start>/.claude/settings.local.json` holds; steps 5 and 10 need the note:

- `there`: it already holds this exact key and value (`<setting>`, character for character). If it does, but it was written earlier in this conversation (by you, in this or an earlier `/memkit:setup` or `/memkit:import` run), note it as not there: this session started before it was written.
- `not there`: anything else (no file, no key, or another value).

The STOP below can change the note to `kept another value`.

1. Write the pointer into `.claude/settings.local.json` of: `<root>`; each child repo other than `.` (`<root>/<repo>`); each extra subfolder the user named in step 1. Tell the user what you do to each file. For each file:
   - missing: Write `{ "autoMemoryDirectory": "<setting>" }` as formatted JSON;
   - present without the key: run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" backup "<root>" "<absolute path of that settings.local.json>"`, then Edit to add the key, keeping every other key;
   - present with this value (`<setting>`): leave it;
   - present with another value: show both values and ask whether to change it.

> **STOP** (only if a file holds another value). Wait for the answer for each such file. If the user says change it, run the same `backup` command first, then Edit. Otherwise leave the file as it is; if that file is `<start>/.claude/settings.local.json`, change the step 4 note to `kept another value`.

2. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" user-setting blockReadsOutsideWorkingDirectories`. If it prints `blockReadsOutsideWorkingDirectories=true`, tell the user that sessions started in a child repo will not see project memory.
3. Tell the user that a session started in any other subfolder that is not a git repo keeps its own hidden memory (a known limit).

## 5. Is this session using the project memory folder?

Your own context for this session names the folder your auto memory is kept in. Compare that path with `<memory>` and `<setting>`. Count two paths as the same folder when they differ only in slash direction (`\` or `/`), drive-letter form (`C:\x`, `C:/x`, `/c/x`) or letter case.

- **Same:** go on to step 6.
- **Different (or no folder named), and the step 4 note is `not there`:** do step 9 (Device record). Then end the run. Tell the user, in plain words: the memory folder and the pointers are in place; to draw up the map and bring old memories in, start a new Claude Code session in `<root>` and run `/memkit:setup` again there; the reason is that Claude Code lets memkit write memory files without asking each time only in a session that started with the pointer already in place. Also list every file created or changed and every backup made. Do nothing else in this run.
- **Different (or no folder named), and the step 4 note is `there`:** Claude Code on this device is not using the setting (step 10 gives the level). Tell the user, once: Claude Code will ask permission for each file memkit writes under `.claude/`. Then go on to step 6.
- **Different (or no folder named), and the step 4 note is `kept another value`:** sessions started in `<start>` use the other memory folder, by the user's choice (step 10 gives the level). Tell the user, once: Claude Code will ask permission for each file memkit writes under `.claude/`. Then go on to step 6.

## 6. The map (only if step 3.2 found no map)

1. Scan the project with the Glob tool: the folders at the top two levels, and a rough count of files per file extension. Skip `.git`, `node_modules` and `.claude`.
2. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" hidden-memory "<root>"`. Each row is `todo`, `done` or `shared`, a tab, a hidden folder name, a tab, a count (for `todo`, the memories not yet sorted in). For a `shared` row, tell the user in one sentence: that hidden folder also holds chats that were not started in this project, so its old memories may belong to another folder; memkit leaves them alone, and they can copy any they want by hand. Never read or use a `shared` folder's memories. For each `todo` or `done` row, read that folder's old memories: its `MEMORY.md` index, and the `name` and `description` in each file's frontmatter.
3. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" show templates/map.md`. It prints the map template. Draft the project's `map.md` from it: keep every section, keep the `working-rules` row, and add one row per proposed area. Base areas on the scan and on the old memories, so every old memory has an area. Area names are lower case with hyphens, never `unsorted` or `archive`.
4. Show the user the whole draft.

> **STOP.** Wait until the user edits or approves the map. Apply their edits and show it again until they approve.

5. Write the approved map to `<memory>/map.md` (if a `map.md` is there already, back it up first). Back up `<memory>/MEMORY.md` with `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" backup "<root>" "<memory>/MEMORY.md"`. Then, for each area except `working-rules`, run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" add-area "<memory>" "<area>" "<what belongs, in one line>"`.

## 7. Sort in old memories

This step runs on every setup run that gets this far, whether or not the map is new, and handles only memories not yet sorted in on this device.

1. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" hidden-memory "<root>"`. If no row is `todo`, go to step 8. A `shared` row is never sorted in: if you have not yet told the user about it in this run, tell them as step 6.2 says.
2. For each `todo` row, with `<hidden>` its folder name, run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" hidden-memory-todo "<root>" "<hidden>"`. It prints the file names still to handle, one per line. Work only on those files.
3. Read `<memory>/map.md`. Read each of those files in `<projects>/<hidden>/memory/` and decide:
   - its area, from the map;
   - whether it is about a dated event that will go stale (a cutover, an outage, a site being offline, a deadline), and if so its review date (the date it should be checked again).
4. If any memory fits no area, propose map changes (a new area, or a wider description for one), or `unsorted` for it. If any dated memory has no clear review date, ask for it. Put all of this in one message, and say the user may also leave any memory out.

> **STOP** (only if step 7.4 asked something). Wait for the answers. To apply approved map changes, run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" backup "<root>" "<memory>/map.md"`, then Edit the map. If there is a new area, back up `<memory>/MEMORY.md` the same way (once per run is enough), then for each new area run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" add-area "<memory>" "<area>" "<what belongs, in one line>"`.

5. Handle each file `<name>.md` in turn:
   1. If the user chose to leave it out, do not copy it.
   2. Otherwise run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" memory-find "<memory>" "<name>.md"`. It prints the path of every file with that name, relative to `<memory>`.
      - **Nothing printed:** copy it (never move it). Write the old file's full content, unchanged, to `<memory>/<area>/<name>.md`. For a dated memory, add `**Review by:** YYYY-MM-DD` as its own line at the end of the copy's body: never in the frontmatter, never in the hidden original. Then add this line under the `## Memories` heading of `<memory>/<area>/INDEX.md` (add the heading at the end if it is missing; skip the line if `](<name>.md)` is there already): `- [<name from the frontmatter>](<name>.md) — <description from the frontmatter>`.
      - **A path printed:** Read that file. If the content is the same, do not copy. If it differs, leave the local file as it is and set the old content aside in the same folder, with no index line. Try `<name>.incoming.md`, then `<name>.2.incoming.md`, `<name>.3.incoming.md`, and so on. Read each one that exists: if its content is the same as the old memory, do not copy. Write to the first name that does not exist. If `memory-find` printed more than one path, use the folder of the area the map gives, and list every path when you propose the merge.
   3. Then run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" mark-sorted "<root>" "<hidden>" "<name>.md"`. Do this for every file, also one left out or not copied, so it is not offered again. Tell the user which ones were left out.
6. For each set-aside copy you wrote: show both versions, say which `modified` time in the frontmatter is newer, and propose one merged text.

> **STOP** (only if step 7.6 has merges). For each merge the user approves: run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" backup "<root>" "<memory>/<path of the local file>"`, then Edit the local file to the merged text, then run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" resolve-incoming "<root>" "<memory>/<path of the set-aside copy>"`. It moves the copy into `<root>/.claude/memkit-backups/` and prints where. Leave the ones the user does not approve as they are; `/memkit:review` lists them later.

## 8. Root CLAUDE.md

Read `<root>/CLAUDE.md`.

- **Over roughly 60 lines:** propose a shorter one that keeps only what the project is, the commands needed to work in it, hard rules that apply everywhere, the list of areas, and a pointer to `.claude/memory/MEMORY.md`. For each part you would remove, show where it goes: the `## Always for this area` section of an area's `INDEX.md` (`working-rules` for how-to-work rules).
- **60 lines or fewer, with no pointer to `.claude/memory/MEMORY.md`:** propose adding the area list and the pointer.
- **Missing:** propose a new one with the five parts above.
- **Otherwise:** change nothing.

Show the proposal as a diff, with the moved parts.

> **STOP** (only if you proposed something). Change `CLAUDE.md` and the area `INDEX.md` files only after the user approves the diff.

Once the user approves:

1. If `<root>/CLAUDE.md` exists, run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" backup "<root>" "<root>/CLAUDE.md"` and tell the user where the copy is. If it fails, change nothing in this step.
2. Put each moved part directly under the `## Always for this area` heading of its area's `INDEX.md`.
3. Write the approved `CLAUDE.md`. Never change a `CLAUDE.md` inside a child repo.

## 9. Device record

Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" project-id "<root>"`. It writes this device's record, `<root>/.claude/memkit.local`.

## 10. Level

Your own context for this session names the folder your auto memory is kept in. Compare that path with `<memory>` and `<setting>`, as in step 5 (slash direction, drive-letter form and letter case do not count).

- **Same:** the level is `Full`.
- **Different (or no folder named), and the step 4 (Pointers) note is `there`:** the level is `Chats plus read-only memory`. Say: "Claude Code on this device is not using the project memory folder, so chats still pack, unpack and reopen, the memory folder still travels with the project and can be read through `CLAUDE.md`, but new memories are saved to Claude Code's own hidden folder until setup sorts them in."
- **Different (or no folder named), and the step 4 (Pointers) note is `kept another value`:** the level is `Chats plus read-only memory` for sessions started in `<start>`. Say: "The settings of `<start>` point Claude Code at another memory folder, by your choice, so new memories from sessions started there are saved in that folder, and the project memory folder is only read, through `CLAUDE.md`."
- **Different (or no folder named), and the step 4 (Pointers) note is `not there`:** if `<start>/.claude/settings.local.json` now holds the pointer, say the level will show when `/memkit:setup` is run again in a new session. Otherwise (no pointer was written for `<start>`), say sessions started in `<start>` keep their own hidden memory, and to run setup from `<root>` to see the level.

## 11. Report

Tell the user, briefly:

- the areas in the map;
- how many memories were sorted in, per area, and any merges still open;
- every file you created or changed, and every backup made;
- anything that was refused or skipped, and what still works;
- the level, in the exact words from step 10.
