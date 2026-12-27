---
name: review
description: Keep this project's memory in order. Proposes repairs to the index files, then goes through memories to keep, update or archive each.
argument-hint: [area]
disable-model-invocation: true
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" *)
---

# memkit review

This keeps the project's memory folder, `<root>/.claude/memory/`, in order. First it proposes repairs to the index files, so each memory is listed once, in its own area's `INDEX.md`, and makes them on the user's yes. Then it goes through memories, those past their review date first, and proposes to keep, update or archive each. Only what the user approves is done. Nothing is ever deleted: archiving moves a memory into `archive/`. Follow the steps in order. Where a step says **STOP**, end your turn and wait for the user's answer.

## Names used below

- `<start>`: the `start` value that `find-root` prints in step 1.1, run on `${CLAUDE_PROJECT_DIR}`: the folder this session started in, in full form.
- `<root>`: the project root (step 1), as an absolute path with no trailing slash.
- `<memory>`: `<root>/.claude/memory`.
- `<only>`: the argument given to this command, "$ARGUMENTS", with any trailing `/` removed. It may be empty. If not, it names the one area whose memories step 6 looks at.
- **area**: a folder directly inside `<memory>`, other than `archive`, that holds an `INDEX.md`. `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" memory-find "<memory>" INDEX.md` prints one line `<area>/INDEX.md` per area; ignore a bare `INDEX.md` and lines with more than one `/`. `<memory>/map.md` says what belongs in each area.
- **index line** of a memory whose file name is `<file>` (the name only, exactly as it is, spaces included): `- [<name>](<file>) — <description>`, with `<name>` and `<description>` from the memory's frontmatter (if one is missing, use the file name without `.md`, or a one-line summary of the body). It goes under the `## Memories` heading of its area's `INDEX.md`; add that heading at the end if it is missing. An `INDEX.md` already **has a line** for `<file>` if `](<file>)`, `](<file>#` or `](<file> "` appears on a list line under its `## Memories` heading (anywhere in the file, if it has no such heading). Lines under `## Always for this area` are rules, not memory lines: never change or remove them (only the import section in step 5 may add one, on the user's yes).

## Rules for the whole run

- Run every script command exactly as written here, one command per Bash call: no `cd`, no pipes, no `&&`. Always quote paths and names.
- Inside `<memory>`, use only the script and the Read and Edit tools (Write only where the import section in step 5 says so). No other shell commands there (`ls`, `cat`, `mv`, `cp`, `mkdir`, `rm`).
- If a script command is refused, stop and tell the user to start a new Claude session at `<root>` and run `/memkit:review` there.
- Before changing or removing lines in any existing file inside `<root>` (an `INDEX.md`, `MEMORY.md`, `map.md`, a memory), run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" backup "<root>" "<absolute path of the file>"`. It prints `backup`, a tab, and where the copy is; tell the user. One backup per file per run is enough, made before its first change. If it fails, do not make that one change: tell the user, then carry on. A failed backup never ends the run. Only adding a line to an `INDEX.md` needs no backup.
- Move a memory only with `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" move-memory "<memory>" "<path>" "<area>"`, with `<path>` relative to `<memory>`. It moves the file to `<memory>/<area>/<same file name>`, making the folder if needed, and prints `moved`, a tab, and the new path relative to `<memory>`. It never changes an index; you do that. Exit 1: something of that name is already there, so nothing moved; tell the user and leave the memory where it is. Exit 2: show its message; nothing moved.
- To check a memory against the project, only read: the Read, Grep and Glob tools. No command that changes anything, nothing over the network.
- Each approval covers only the change it names.

**Never:**

- delete a memory or any other file;
- write over an existing file in `<memory>`;
- move a file by any means other than `move-memory` (a set-aside copy is moved away only by `resolve-incoming`, in step 5);
- change a memory without a proposal the user approved;
- create, change or delete any `.gitignore`;
- change anything in the project outside `.claude/` (only the `git-exclude` command in step 2 writes elsewhere, into git's own exclude file).

## 1. Project root

1. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" find-root "${CLAUDE_PROJECT_DIR}"`. It prints six lines: `root=<path>`, `start=<path>` (this session's start folder), `source=pointer` or `source=start`, `start_in_root=yes` or `start_in_root=no` (whether the start folder is the root or inside it), `root_is_home=yes` or `root_is_home=no` (whether the root is the home folder or a folder above it), and `memory_setting=<path>` (review does not use it). `<root>` is the `root` value, and `<start>` the `start` value. If `root_is_home=yes`: tell the user, in one sentence, that the home folder cannot be a project, because every chat on this device would count as its chats. Ask them to name the project folder, and wait at the STOP at the end of this step with nothing else done (skip steps 1.2 to 1.5).
2. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" memory-find "<memory>" map.md`. If no line it prints is exactly `map.md`, tell the user this project's memory is not set up and to run `/memkit:setup`. End the run.
3. If `<only>` is not empty, run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" memory-find "<memory>" INDEX.md`. If no line is exactly `<only>/INDEX.md`, tell the user there is no area named `<only>`, list the areas, and end the run.
4. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" child-repos "<root>"`. A line `.` means `<root>` is a git repo, or a folder inside a larger git repo.
5. Tell the user the root, that its memory folder is set up, and the area to review if `<only>` is given. Only while `<root>` is the `root` value from step 1.1, add by its lines:
   - the `root` and `start` values are the same: nothing more.
   - they differ, and `start_in_root=yes`: say "This session was started in `<start>`, a folder inside the project at `<root>`; review works on the whole project's memory at `<root>`."
   - they differ, and `start_in_root=no`: say "This session was started in `<start>`; its settings name the memory of the project at `<root>`." Ask which folder is the project: `<root>`, or `<start>`.

   Ask if this is the right project.

> **STOP.** Change nothing until the user answers. Then:
> - a clear yes to `<root>`, only when the latest `find-root` run in this step printed `root_is_home=no`: go on with step 2;
> - only when you asked which folder is the project, `<start>`: take `<start>` as `<root>` and start again at step 1.2;
> - another folder named as the root: it is used as named. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" find-root "<folder>" --named` (for a relative path, `"<start>/<folder>"`). With `--named`, the folder itself is the root. If it exits 2, tell the user it is not a folder and ask again, at this STOP. If it prints `root_is_home=yes`, tell the user the home folder cannot be a project and ask again, at this STOP. Otherwise take its `root` value as `<root>` and start again at step 1.2;
> - anything else, or no clear answer: end the run; nothing was changed.

## 2. Keep memkit files out of git

This run writes copies into `<root>/.claude/memkit-backups/` and review dates into `<root>/.claude/memkit.local`. If `child-repos` printed `.`, run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" git-exclude "<root>" .claude/settings.local.json .claude/memory/ .claude/memkit.local .claude/memkit-backups/`. It is safe to run again.

Your own context for this session names the folder your auto memory is kept in. If it is not `<memory>` (count two paths as the same folder when they differ only in slash direction, drive-letter form such as `C:\x`, `C:/x` or `/c/x`, or letter case), tell the user once: this session is not using the project memory folder, so Claude Code will ask permission for each memory file this run changes.

## 3. Repairs to the index files

Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" check-drift "<memory>"`. Each row is a kind, a tab, then details; paths are relative to `<memory>`. No rows means nothing to repair: go to step 6. Keep the output; steps 4, 5 and 8 use it.

First work out the repairs, without changing anything: go through the rows by kind, in the order below, and note each planned repair (the file, and the exact line to add or remove). A line this step leaves unchanged is listed in the report (step 8) for the user to decide.

1. `stray-top-line`, a tab, `<target>`, a tab, the whole line: a list line in `MEMORY.md` (which should list areas only) whose link points at `<target>`, a `.md` path inside `<memory>` (any `#part` already cut off). `<file>` is the last part of `<target>`. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" memory-find "<memory>" "<file>"`. It prints the path of every file with that name. Compare them with `<target>` (drop a leading `./` from `<target>` first):
   - `<target>` is printed, and it is `<area>/<file>` in an area: plan to add the stray line to `<area>/INDEX.md` under `## Memories`, with its link target changed to `<file>` (unless it has a line for `<file>`), and to remove the stray line from `MEMORY.md`.
   - `<target>` is printed, and it is a memory out of place (at the top of `<memory>`, or in a folder that is not an area): leave the line; it is handled with that memory in step 4.
   - `<target>` is not printed (nothing is at the linked path), and exactly one path is printed, `<area>/<file>` in an area: the same repair as the first case, for that file. Say where it was found.
   - anything else (`<target>` is under `archive/`; or nothing is at the linked path and the name is found only under `archive/`, more than once, or not at all): do not change `MEMORY.md`.
2. `no-index-line`, a tab, `<path>`: a memory with no line in its folder's `INDEX.md` (where that file has a `## Memories` heading, only list lines under it count). If `<path>` is `<area>/<file>` in an area, plan to add its index line to `<area>/INDEX.md`, unless it has a line for `<file>` under `## Memories`, or a repair planned above already adds one. Otherwise (a file at the top of `<memory>`, or in a folder that is not an area) the memory is out of place: leave it for step 4.
3. `dead-index-line`, a tab, `<index>` (an `INDEX.md`), a tab, `<target>`: a line in `<index>` whose link points at nothing. The linked path is `<target>` taken from the folder of `<index>`. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" memory-find "<memory>" "<last part of target>"`. If one printed path is the linked path itself, change nothing. Otherwise, only if the line is a list line under the `## Memories` heading of `<index>` and its link is `(<target>)` (or `<target>` followed by a `#part` or a title): plan to remove that line from `<index>`, and if `memory-find` printed paths, say where the memory is now (moved, or under `archive/`). In any other case (`<index>` has no `## Memories` heading, or the line is not under it) change nothing.
4. `unsorted` and `incoming` rows are handled in steps 4 and 5.

If you planned no repair, go to step 4. Otherwise show the user all the planned repairs as one numbered list: for each, the file, and the exact line to add or remove. Ask for a clear yes to make them.

> **STOP** (only if you listed repairs). On a clear yes: make the repairs in the list order. Back up `MEMORY.md` or an `INDEX.md` before the first line is removed from it (adding a line to an `INDEX.md` needs no backup), Edit, and report each repair in one line, with the backup path if one was made. On anything else, or no clear answer: change nothing here and go on with step 4; the report (step 8) says the repairs were skipped.

## 4. Questions on filing

Each `unsorted` row (`unsorted`, a tab, `<path>`) and each out-of-place memory from step 3.2: Read it and `<memory>/map.md`, and propose an existing area for it, or a new area, or leaving it where it is. A new area needs a name (lower case with hyphens, never `unsorted` or `archive`), one line on what belongs in it, and one on which files or topics mean that area. Put all of these in one message. If there are none, go to step 5.

> **STOP.** Wait for the answers. Do only what the user clearly approved and leave the rest as it is. Then:
>
> - **A new area:** back up `<memory>/map.md` and Edit it to add the area's row to the `## Areas` table: `` | `<area>` | <what belongs> | <files or topics> | ``. Back up `<memory>/MEMORY.md`, then run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" add-area "<memory>" "<area>" "<what belongs, in one line>"`.
> - **A memory to file in `<area>`:** run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" move-memory "<memory>" "<path>" "<area>"`. On `moved`: add its index line to `<area>/INDEX.md` unless it has a line for the file; if the old folder's `INDEX.md` has a line for the file, back it up and remove that line; if step 3.1 left a stray line whose `<target>` was this memory's old path, back up `MEMORY.md` and remove that line.

## 5. Set-aside copies

Only if step 3's output had `incoming` rows. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" show skills/import/SKILL.md`. It prints the import command's instructions. Carry out its section named "Set-aside memories", with the rules from that file but with this file's `<root>` and `<memory>` (the ones confirmed in step 1 here). Skip that section's paragraph that starts "Before the first merge" and its STOP: merging later is a choice for import only. Where that section says to go to another step, go to step 6 of this file instead.

## 6. Review memories

1. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" review-list "<memory>"`. Each row is four fields with a tab between them: status, review date, `modified` date, path (relative to `<memory>`). Status is `overdue` (its `**Review by:**` date has passed), `dated` (that date is today or later) or `undated` (no such line). Either date may be empty. The rows are already in review order: past their review date first, then the ones not looked at for longest (this device remembers the day each memory was last reviewed here, step 7). Archived memories and set-aside copies are not listed.
2. If `<only>` is not empty, keep only the rows whose path starts with `<only>/`. This is "the list".
3. Take the first ten rows of the list, in order (more only if the user has asked for more in this conversation). If the list is empty, say so and go to step 8.
4. For each of them: Read the memory, then check what it claims against the project's current files with Read, Grep and Glob. Propose one of:
   - `keep`: it still holds, or it cannot be checked from the files (say so).
   - `update`: show the new text in full, or the exact lines that change, old and new.
   - `archive`: it no longer holds, or what it is about is over.

   Add one line of reasoning that names what you checked. Never propose `archive` only because a memory is old. For an `overdue` memory, also say its review date has passed and ask: if it still holds, which new date to set, or whether the memory is no longer time-bound and the line should go. Either change is an `update`.
5. Show all the proposals together, numbered, each with its path. Ask the user to answer each by number: yes, another choice, or skip.

> **STOP.** Wait for the answers. Anything not clearly approved is left as it is. Do not ask about it again in this run.

## 7. Apply what was approved

For each memory, by the user's answer:

- **keep:** change nothing.
- **update:** back up the memory, then Edit it to the approved text. On the `**Review by:** YYYY-MM-DD` line, set the date the user agreed to, or remove the line if they said the memory is no longer time-bound.
- **archive:** run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" move-memory "<memory>" "<path>" archive`. On `moved`, back up the old folder's `INDEX.md` and remove the line for the memory's file; archived memories get no index line. On exit 1, a memory of the same name is already in `archive/`: tell the user it was not moved and stays as it is, and count it as left undecided.

Then, if any memory was kept or updated in this run, run once `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" mark-reviewed "<root>" "<file name>" "<file name>" ...`, with the file name only (no folder) of every memory the user approved as `keep` and every memory whose update was made. Leave out those left undecided, archived, or whose update was skipped. This records today as their review date on this device, so the next run moves on to others.

## 8. Report

Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" check-drift "<memory>"` again. Then tell the user, briefly:

- the repairs made in steps 3 to 5, or that the step 3 repairs were skipped, and any rows `check-drift` still prints (what was left open);
- each line steps 3.1 and 3.3 left unchanged, with its file and why, for the user to decide;
- how many memories were kept, updated, archived, and left undecided;
- how many memories in the list were not looked at in this run;
- that the review dates are kept on this device only, so another device may offer the same memories again;
- every backup path printed in this run (all under `<root>/.claude/memkit-backups/`).
