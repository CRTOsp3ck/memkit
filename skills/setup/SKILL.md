---
name: setup
description: Set up structured, in-project memory for this project on this device.
argument-hint: [project-root]
disable-model-invocation: true
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" *)
---

# memkit setup

This sets up the project's memory in `<root>/.claude/memory/`, filed by area, copies old memories into it, and points Claude Code on this device at it. Follow the steps in order. Where a step says **STOP**, end your turn and wait for the user's answer.

Tell the user at the start: Claude Code will ask them to allow reading the old memory files and writing the settings files. Those prompts are expected.

## Names used below

- `<root>`: the project root (step 1), as an absolute path with no trailing slash.
- `<memory>`: `<root>/.claude/memory`.
- `<projects>`: what `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" projects-dir` prints. Claude Code's hidden folders are inside it. Old memories for a hidden folder `<hidden>` are the `.md` files in `<projects>/<hidden>/memory/` (a flat folder; list it with the Glob tool; its `MEMORY.md` is an index, not a memory).
- `<config>`: the folder that holds `<projects>`. User settings are in `<config>/settings.json`.
- `<start>`: `${CLAUDE_PROJECT_DIR}`, the folder this session started in.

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
- delete any file. A set-aside `.incoming.md` copy is moved away with `resolve-incoming` (step 5), never deleted.

## 1. Project root and child repos

1. The argument given to this command (it may be empty): "$ARGUMENTS". `<root>` is that argument if it is not empty, else `<start>`. If it is relative, take it from `<start>`.
2. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" projects-dir` to learn `<projects>`. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" child-repos "<root>"`. It prints one path per line, relative to `<root>`. A line `.` means `<root>` is itself a git repo; every other line is a child repo.
3. Tell the user: the root, whether it is a git repo, and the child repos. If `<start>` is not `<root>`, add that setup works best from a session started at `<root>`, and offer to stop so they can do that. Ask:
   - Is this the right root and the right set of repos?
   - Do you start Claude in any other subfolder that should use this memory?

> **STOP.** Change nothing until the user confirms. If they give another root, start step 1 again with it.

## 2. Keep memkit files out of git

Do this before anything is created or changed. It is safe to run again, and works before the files exist.

1. For each child repo other than `.`, run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" git-exclude "<root>/<repo>" .claude/settings.local.json`.
2. If `child-repos` printed `.`, run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" git-exclude "<root>" .claude/settings.local.json .claude/memory/ .claude/memkit.local .claude/memkit-backups/`.

## 3. Memory folder

1. Only if `<start>` is a child repo or inside one: Read `<memory>/MEMORY.md` with the Read tool.
   - It reads, or the file does not exist: go on.
   - Permission is refused: Read `<root>/<repo>/.claude/settings.local.json` for the child repo `<repo>` that holds `<start>`.
     - If its `permissions.additionalDirectories` does not yet list `<memory>`, add it (create `permissions` or the list if missing, keep every existing entry; if the file exists, first run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" backup "<root>" "<root>/<repo>/.claude/settings.local.json"`). Tell the user you did, and ask them to start a new session and run `/memkit:setup` again (best at `<root>`).
     - If it already lists `<memory>`, tell the user plainly: on this device, project memory works only for sessions started at the project root. Never fall back to memory per repo.
     - In both cases, run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" git-exclude "<root>/<repo>" .claude/settings.local.json`, then end the run.
2. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" memory-find "<memory>" map.md`. If it prints nothing, there is no map yet: run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" init-memory "<root>"`.

## 4. The map (only if step 3.2 ran `init-memory`)

1. Scan the project with the Glob tool: the folders at the top two levels, and a rough count of files per file extension. Skip `.git`, `node_modules` and `.claude`.
2. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" hidden-memory "<root>"`. Each row is `todo`, `done` or `shared`, a tab, a hidden folder name, a tab, a count (for `todo`, the memories not yet sorted in). For a `shared` row, tell the user in one sentence: the old memories in that folder may belong to another folder with a look-alike name, so memkit leaves them alone, and they can copy any they want by hand. Never read or use a `shared` folder's memories. For each `todo` or `done` row, read that folder's old memories: its `MEMORY.md` index, and the `name` and `description` in each file's frontmatter.
3. Read `${CLAUDE_PLUGIN_ROOT}/templates/map.md`. Draft the project's `map.md` from it: keep every section, keep the `working-rules` row, and add one row per proposed area. Base areas on the scan and on the old memories, so every old memory has an area. Area names are lower case with hyphens, never `unsorted` or `archive`.
4. Show the user the whole draft.

> **STOP.** Wait until the user edits or approves the map. Apply their edits and show it again until they approve.

5. Write the approved map to `<memory>/map.md`. For each area except `working-rules`, run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" add-area "<memory>" "<area>" "<what belongs, in one line>"`.

## 5. Sort in old memories

This step runs on every setup run, whether or not the map is new, and handles only memories not yet sorted in on this device.

1. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" hidden-memory "<root>"`. If no row is `todo`, go to step 6. A `shared` row is never sorted in: if you have not yet told the user about it in this run, tell them as step 4.2 says.
2. For each `todo` row, with `<hidden>` its folder name, run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" hidden-memory-todo "<root>" "<hidden>"`. It prints the file names still to handle, one per line. Work only on those files.
3. Read `<memory>/map.md`. Read each of those files in `<projects>/<hidden>/memory/` and decide:
   - its area, from the map;
   - whether it is about a dated event that will go stale (a cutover, an outage, a site being offline, a deadline), and if so its review date (the date it should be checked again).
4. If any memory fits no area, propose map changes (a new area, or a wider description for one), or `unsorted` for it. If any dated memory has no clear review date, ask for it. Put all of this in one message, and say the user may also leave any memory out.

> **STOP** (only if step 5.4 asked something). Wait for the answers. To apply approved map changes, run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" backup "<root>" "<memory>/map.md"`, then Edit the map, and for each new area run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" add-area "<memory>" "<area>" "<what belongs, in one line>"`.

5. Handle each file `<name>.md` in turn:
   1. If the user chose to leave it out, do not copy it.
   2. Otherwise run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" memory-find "<memory>" "<name>.md"`. It prints the path of every file with that name, relative to `<memory>`.
      - **Nothing printed:** copy it (never move it). Write the old file's full content, unchanged, to `<memory>/<area>/<name>.md`. For a dated memory, add `**Review by:** YYYY-MM-DD` as its own line at the end of the copy's body: never in the frontmatter, never in the hidden original. Then add this line under the `## Memories` heading of `<memory>/<area>/INDEX.md` (add the heading at the end if it is missing; skip the line if `](<name>.md)` is there already): `- [<name from the frontmatter>](<name>.md) — <description from the frontmatter>`.
      - **A path printed:** Read that file. If the content is the same, do not copy. If it differs, leave the local file as it is and set the old content aside in the same folder, with no index line. Try `<name>.incoming.md`, then `<name>.2.incoming.md`, `<name>.3.incoming.md`, and so on. Read each one that exists: if its content is the same as the old memory, do not copy. Write to the first name that does not exist. If `memory-find` printed more than one path, use the folder of the area the map gives, and list every path when you propose the merge.
   3. Then run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" mark-sorted "<root>" "<hidden>" "<name>.md"`. Do this for every file, also one left out or not copied, so it is not offered again. Tell the user which ones were left out.
6. For each set-aside copy you wrote: show both versions, say which `modified` time in the frontmatter is newer, and propose one merged text.

> **STOP** (only if step 5.6 has merges). For each merge the user approves: run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" backup "<root>" "<memory>/<path of the local file>"`, then Edit the local file to the merged text, then run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" resolve-incoming "<root>" "<path of the set-aside copy>"`. It moves the copy into `<root>/.claude/memkit-backups/` and prints where. Leave the ones the user does not approve as they are; `/memkit:review` lists them later.

## 6. Root CLAUDE.md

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

## 7. Pointers

The pointer is the key `"autoMemoryDirectory": "<memory>"` (the absolute path). Before changing anything, note whether `<start>/.claude/settings.local.json` already holds this exact key and value; step 9 needs it.

1. Write the pointer into `.claude/settings.local.json` of: `<root>`; each child repo other than `.` (`<root>/<repo>`); each extra subfolder the user named in step 1. For each file:
   - missing: Write `{ "autoMemoryDirectory": "<memory>" }` as formatted JSON;
   - present without the key: run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" backup "<root>" "<absolute path of that settings.local.json>"`, then Edit to add the key, keeping every other key;
   - present with this value: leave it;
   - present with another value: show both values and ask. **Wait for the answer.** If the user says change it, run the same `backup` command first, then Edit.
2. Read `<config>/settings.json`, if it exists. If `permissions.blockReadsOutsideWorkingDirectories` is `true`, tell the user that sessions started in a child repo will not see project memory.
3. Tell the user that a session started in any other subfolder that is not a git repo keeps its own hidden memory (a known limit).

## 8. Device record

Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" project-id "<root>"`. It writes this device's record, `<root>/.claude/memkit.local`.

## 9. Level

Your own context for this session names the folder your auto memory is kept in. Compare that path with `<memory>`.

- **Same:** the level is `Full`.
- **Different (or no folder named), and the pointer was already in `<start>`'s file before this run:** the level is `Chats plus read-only memory`. Say: "Claude Code on this device is not using the project memory folder, so chats still pack, unpack and reopen, the memory folder still travels with the project and can be read through `CLAUDE.md`, but new memories are saved to Claude Code's own hidden folder until setup sorts them in."
- **Different, and this run wrote the pointer into `<start>`'s file:** say the level will show when `/memkit:setup` is run again in a new session.
- **Different, and `<start>` has no pointer:** say sessions started in `<start>` keep their own hidden memory; run setup from `<root>` to see the level.

## 10. Report

Tell the user, briefly:

- the areas in the map;
- how many memories were sorted in, per area, and any merges still open;
- every file you created or changed, and every backup made;
- anything that was refused or skipped, and what still works;
- the level, in the exact words from step 9.
