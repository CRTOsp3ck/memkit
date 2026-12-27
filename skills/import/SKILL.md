---
name: import
description: Unpack a memkit pack from another device into this project: memory, CLAUDE.md and chats.
argument-hint: <pack.tar.gz>
disable-model-invocation: true
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" *)
---

# memkit import

This unpacks a pack made by `/memkit:export` on another device: chats go where Claude Code on this device keeps this project's chats, the memory folder is merged into `<root>/.claude/memory/`, and the root `CLAUDE.md` is added or offered. It must run in a session started in the project root. Follow the steps in order. Where a step says **STOP**, end your turn and wait for the user's answer.

Tell the user at the start: Claude Code may ask them to allow memkit's script commands, and reading and writing some files. Those prompts are expected.

## Names used below

- `<start>`: the `start` value that `find-root` prints in step 1.1, run on `${CLAUDE_PROJECT_DIR}`: the folder this session started in, in full form.
- `<root>`: the project root (step 1), as an absolute path with no trailing slash.
- `<memory>`: `<root>/.claude/memory`.
- `<projects>`: what `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" projects-dir` prints. Claude Code's hidden chat folders are inside it.
- `<config>`: the folder that holds `<projects>`. User settings are in `<config>/settings.json`.
- `<pack>`: the pack's path: the argument given to this command, "$ARGUMENTS", or the path the user gives in step 1. If it is relative, take it from `<start>`. If it starts with `~`, write `$HOME` in place of the `~`, inside the double quotes.

## Rules for the whole run

- Run every script command exactly as written here, one command per Bash call: no `cd`, no pipes, no `&&`. Always quote paths.
- Inside `<memory>`, use only the script and the Read, Write and Edit tools. No other shell commands there (`ls`, `cat`, `cp`, `mkdir`, `rm`).
- Never open, read or print a chat file. You need only the script's output.
- If a script command is refused, stop and tell the user to start a new Claude session at `<root>` and run `/memkit:import` there.
- Before changing any file inside `<root>` that already exists, run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" backup "<root>" "<absolute path of the file>"`. It prints `backup`, a tab, and where the copy is; tell the user. If it fails, do not make that one change: tell the user, then carry on with the next step. A failed backup never ends the run. (`<config>/settings.json` is outside `<root>`; step 7 says how to handle it.)
- Never Write over an existing file in `<memory>`. An existing file there is changed only with Edit, after the user approves.
- Edit JSON only with Read then Edit (or Write when the file does not exist), keeping every other key as it was. If a file is not valid JSON, do not touch it; tell the user.
- Each approval covers one change only. A yes to one merge never covers another, and a yes to anything else never covers a settings change.

**Never:**

- delete or change a chat file, or delete, move or change anything else under `<projects>` (only the script writes there);
- create, change or delete any `.gitignore`;
- change `<config>/settings.json` or any other user setting without the user's yes to that one change;
- upload, send or share the pack, or offer to;
- write over an existing file in `<memory>`;
- delete any file. A set-aside copy (`*.incoming.md`, `CLAUDE.md.incoming`, `CLAUDE.md.<number>.incoming`) is moved away with `resolve-incoming`, never deleted.

## 1. Project root and pack

1. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" find-root "${CLAUDE_PROJECT_DIR}"`. It prints six lines: `root=<path>`, `start=<path>` (this session's start folder), `source=pointer` or `source=start`, `start_in_root=yes` or `start_in_root=no` (whether the start folder is the root or inside it), `root_is_home=yes` or `root_is_home=no` (whether the root is the home folder or a folder above it), and `memory_setting=<path>` (the full path of `<memory>` in the form Claude Code on this system reads; step 9 uses it). `<root>` is the `root` value, and `<start>` the `start` value. These are the step 1 lines unless the STOP below changes them. Then, by its lines:
   - `root_is_home=yes`: tell the user, in one sentence, that the home folder cannot be a project, because every chat on this device would count as its chats. Ask them to start Claude Code in the project folder and run `/memkit:import` with the pack again there. End the run; nothing was changed.
   - the `root` and `start` values are the same: go on with step 1.2.
   - they differ, and `start_in_root=yes`: tell the user: "This session was started in `<start>`, a folder inside the project at `<root>`; import works on the whole project at `<root>`." Chats can only be placed right from a session started in the project root, so ask them to start Claude Code in `<root>` and run `/memkit:import` with the pack again there. End the run; nothing was changed.
   - they differ, and `start_in_root=no`: tell the user: "This session was started in `<start>`; its settings name the memory of the project at `<root>`." Then ask which folder is the project to import into: `<root>`, or `<start>`, the folder this session was started in.

> **STOP** (only if you asked which folder is the project). Then, by the answer:
> - `<root>`: chats can only be placed right from a session started in the project root, so ask the user to start Claude Code in `<root>` and run `/memkit:import` with the pack again there. End the run; nothing was changed.
> - `<start>`: run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" find-root "<start>" --named` (with `--named`, the folder itself is the root). Its lines are the step 1 lines from here on, and `<root>` is their `root` value. Go on.
> - anything else, or no clear answer: end the run; nothing was changed.

2. If "$ARGUMENTS" is empty, ask the user for the path of the pack file.

> **STOP** (only if you asked for the path). Wait for the path. Do nothing else until they give it.

3. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" projects-dir` to learn `<projects>`. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" child-repos "<root>"`. It prints one path per line, relative to `<root>`. A line `.` means `<root>` is a git repo, or a folder inside a larger git repo; every other line is a child repo.
4. Tell the user: the root, whether it is a git repo (or inside one), the child repos, and the pack. Then list the settings files step 9 will write if the project's memory is set up after the import (it then has a `map.md`), so the user's yes covers them: `.claude/settings.local.json` in `<root>` and in each child repo other than `.`, each getting the key `"autoMemoryDirectory": "<setting>"`, with `<setting>` the `memory_setting` value of the step 1 lines. Read each one first (do not change it) and mark it `will be created`, `will get one key added, backed up first`, `already set, left as it is`, or `holds another value; step 9 will ask you` (show the value). Add that each extra subfolder they name below gets the same, and that naming it is their yes for that file. Ask:
   - Is this the right root and the right set of repos, and may the import write these settings files?
   - Do you start Claude in any other subfolder that should use this memory?

> **STOP.** Change nothing until the user confirms. A yes to the root that leaves out the settings files means step 9 writes no settings file. If they name another root, end the run: tell them to start Claude Code in that folder and run `/memkit:import <pack>` there. Chats can only be placed right from a session started in the root.

## 2. Keep memkit files out of git

Do this before anything is written. It is safe to run again, and works before the files exist.

1. For each child repo other than `.`, run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" git-exclude "<root>/<repo>" .claude/settings.local.json`.
2. If `child-repos` printed `.`, run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" git-exclude "<root>" .claude/settings.local.json .claude/memory/ .claude/memkit.local .claude/memkit-backups/`.

## 3. Import

Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" import "<pack>" "<root>" --session-id "${CLAUDE_SESSION_ID}"`, followed by any options added in this step or step 4.

- **Exit 0:** stdout is `key=value` lines. Keep the whole output; later steps use it. Any `ambiguous` line on stderr names a memory found in more than one place here; step 5 handles it.
- **Exit 3:** the pack is from another project. Show the user its `source_root` line (where the pack was made) and `<root>`.

  > **STOP.** Only on the user's yes, run the same command again with `--other-project-ok` added, and keep that option on every later run. On no, end the run; nothing was imported.

- **Exit 4:** tell the user: Claude Code keeps each project's chats in a hidden folder named after the folder it was started in, and the import either could not find the one for this session or found that this session was not started in `<root>`, so it does not know where the chats belong. Ask them to start Claude Code in the project root folder (`<root>`) and run `/memkit:import <pack>` again. Do not guess a folder. End the run.
- **Exit 2:** show the message (no such pack, not a memkit pack, or the pack holds a symbolic link or an unsafe path and was refused). Nothing was imported. End the run.
- **Any other exit:** show the message. Chats already copied stay; running the command again carries on. End the run.

## 4. Groups with no folder here

Only if `pending_groups` is not empty. It is a comma-separated list of chat groups (folders relative to the project root on the other device) that do not exist under `<root>`. Their chats were not imported. For each group, ask the user to choose one:

- put its chats with another folder in this project: they give its path relative to `<root>` (`.` for the root, or a child repo);
- import it anyway under the same relative path;
- skip it.

> **STOP.** Wait for an answer for every group. If every group is skipped, go to step 5. Otherwise run the step 3 command again with one option per group: `--group-map "<group>=<other folder>"`, `--group-map "<group>=<group>"` or `--group-map "<group>=skip"`.

The second run skips everything the first one already brought in. For the report, combine the two outputs this way (a run that exited 3 printed no counts and does not count as a run here): `chats_added`, `chats_replaced` and `cleanup_risk` are the first run's plus the second's; `chats_conflict` is the second run's; `chats_skipped` is the second run's minus the first run's `chats_added` and `chats_replaced`; `skipped_groups` is the second run's; `backup_dir` is each run's that is not empty (report both if they differ); every other key is the first run's.

## 5. Set-aside memories

Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" check-drift "<memory>"`. If it fails with `not a folder`, there is no memory folder: go to step 6. Use only its `incoming` rows; each names a set-aside copy, relative to `<memory>`: the pack's version of a file that differs from the one here. Other rows are for `/memkit:review`; ignore them. Do this even if `memory_incoming` and `memory_ambiguous` are 0, because indexes and the map are set aside without being counted. If there are no `incoming` rows, go to step 6.

**Before the first merge.** Your own context for this session names the folder your auto memory is kept in. Compare it with `<memory>` and with the `memory_setting` value of the step 1 lines; count two paths as the same folder when they differ only in slash direction (`\` or `/`), drive-letter form (`C:\x`, `C:/x`, `/c/x`) or letter case. If that folder is `<memory>`, go on to the copies below. If it is another folder (or none is named), this session is not using the project memory folder, so Claude Code will ask permission for each memory file changed. Tell the user that, once, and ask them to choose: merge now, or leave the set-aside copies as they are and merge them later with `/memkit:review`, in a new session started after this import (once Claude Code uses the project memory folder there, it will not ask each time).

> **STOP** (only if this session is not using the project memory folder). On "merge now": go on to the copies below. On anything else ("later", or no clear answer): change nothing here and go to step 6; the report lists the copies left.

Take the copies one at a time. For each, find the local file it belongs to:

- `INDEX.incoming.md`, `MEMORY.incoming.md` or `map.incoming.md` (or the same with `.2`, `.3` and so on before `.incoming.md`): the `INDEX.md`, `MEMORY.md` or `map.md` in the same folder. If that file does not exist here, propose to keep the copy as that file: on yes, Write its content to `INDEX.md`, `MEMORY.md` or `map.md` in the same folder, then run `resolve-incoming` on the copy as below; on no, leave the copy.
- Any other `<name>.incoming.md` or `<name>.<number>.incoming.md`: run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" memory-find "<memory>" "<name>.md"`. It prints the path of every file with that name, relative to `<memory>`. If it prints more than one, list them all and propose the one in the area `map.md` gives. If it prints nothing (the local file was moved or renamed since), propose to keep the copy as the memory: on yes, Write its content to `<name>.md` in the same folder, back up that folder's `INDEX.md` and Edit it to add the memory's line under `## Memories`, then run `resolve-incoming` on the copy as below.

Read both files. For a memory: show both versions, say which `modified` time in the frontmatter is newer, and propose one merged text.

For an index, the map or `MEMORY.md`, the local file wins: a memory archived or moved here stays archived or moved. Start from the local file as it is and propose only these additions:

- `INDEX.md`, under `## Memories`: add an incoming line only if the file it links to exists in that folder and no local line links to the same file.
- `INDEX.md`, under `## Always for this area`: these are rules, not memory lines. Keep the local ones; list each incoming line that is not there locally, for the user to choose.
- `map.md` (rows of the `## Areas` table) and `MEMORY.md` (area lines after `<!-- memkit:areas -->`): one row per area. Add a row only for an area that is in the pack's file and not in the local one (for `MEMORY.md`, only if `<memory>/<area>/INDEX.md` exists). Where both have a row for the same area and the rows differ, show both and ask which to keep; the local one is the default.
- Everything else in these files stays as it is locally.

Show the user what will be added, and both versions of any row that differs.

> **STOP**, for each copy on its own. Only on the user's yes to this copy: run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" backup "<root>" "<memory>/<path of the local file>"`, then Edit the local file to the merged text (with the user's choices), then run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" resolve-incoming "<root>" "<memory>/<path of the set-aside copy>"`. It moves the copy into `<root>/.claude/memkit-backups/` and prints where. If the user says no, leave both files as they are; `/memkit:review` lists them later. Then go to the next copy.

## 6. Root CLAUDE.md

- `claude_md=copied`: the pack's `CLAUDE.md` was added; there was none here.
- `claude_md=same` or `absent`: nothing to do.
- `claude_md=incoming`: the pack's version is in `<root>/<claude_md_incoming>`, the name in the `claude_md_incoming` line: `CLAUDE.md.incoming`, or `CLAUDE.md.2.incoming`, `CLAUDE.md.3.incoming` and so on when an older set-aside copy that differs was still there (it is never written over; name any such older copy to the user, and leave it). Read both and show the diff from `CLAUDE.md` to `<claude_md_incoming>`. Ask the user to choose: keep this device's version, take the pack's, take a merged text you propose, or decide later.

  > **STOP.** Then:
  > - pack's or merged: run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" backup "<root>" "<root>/CLAUDE.md"`, tell the user where the copy is, then Write the chosen text to `<root>/CLAUDE.md`;
  > - for keep, pack's or merged: then run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" resolve-incoming "<root>" "<root>/<claude_md_incoming>"`;
  > - decide later: leave both files.

## 7. Old chats and the cleanup setting

Only if `cleanup_risk` is above 0. Tell the user how many imported chats (`cleanup_risk`) are older than `cleanup_period` days, and that Claude Code deletes chats older than that when it starts. Offer to raise `cleanupPeriodDays` in `<config>/settings.json`, and say that this setting covers every project on this device, not only this one. Suggest `3650` (about ten years); this is only a suggestion, and the user may give another number (then use theirs below). Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" user-setting cleanupPeriodDays`. It prints `cleanupPeriodDays=` and the value set now (nothing after the `=` if it is not set, which means 30). Show the change: the value now (or "not set") and the new number.

Do not run `backup` on this file (it is outside the project). Instead tell the user the value now (or that there was none), so they can put it back.

> **STOP.** Ask this on its own, never together with another question. Only on yes: Read `<config>/settings.json` and make that one change, keeping every other key:
> - the key is there: Edit only its number;
> - the key is not there: Edit to add `"cleanupPeriodDays": <number>` as the first key (with a comma after it if other keys follow);
> - the file does not exist: Write `{ "cleanupPeriodDays": <number> }`.
>
> On no: tell the user those chats may be deleted by Claude Code once they are older than `cleanup_period` days, and go on.

## 8. Claude Code version and account

Compare `pack_claude_version` with `local_claude_version` (dotted numbers, part by part), and `pack_account` with `local_account`.

- Pack version newer than the local one: warn that this device's Claude Code is older than the one that made the pack, so some chats may not reopen until Claude Code is updated here.
- Both accounts known and different: tell the user the pack was made under a different Claude account from the one used on this device. memkit has not tested reopening chats across accounts, so they may or may not reopen here. The import itself is not affected. This is a warning only; carry on.
- `local_claude_version` or `local_account` empty: say plainly that you could not compare the version (or the account), because this device's value could not be read. If a pack value is empty, say the same.

## 9. Pointers, device record and level

Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" memory-find "<memory>" map.md`. If no line it prints is exactly `map.md`, the project has no memory folder set up here: only run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" project-id "<root>"` (it writes this device's record), and in the report tell the user to run `/memkit:setup` to set up memory.

Otherwise, run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" show skills/setup/SKILL.md`. It prints the setup command's instructions. Carry out its sections named "Pointers", "Device record" and "Level", in that order, using the names and rules from that file. Where they refer to the project root, child repos or extra subfolders from an earlier setup step, use the ones the user confirmed in step 1 here; its `<setting>` is the `memory_setting` value of the step 1 lines here. If the user said no to the settings files in step 1, carry out "Pointers" only as far as its note on `<start>/.claude/settings.local.json`: write no settings file, and say so in the report.

## 10. Report

Tell the user, briefly:

- chats: `chats_added` added, `chats_skipped` already here, `chats_replaced` replaced by a longer copy (the shorter one is kept in `<root>/.claude/memkit-backups/`), `chats_conflict` in conflict. If there are conflicts: the local copies were kept and the pack's are in the folder named like the pack without `.tar.gz`, plus `-conflicts`, next to the pack; give its path;
- groups mapped or skipped in step 4 (`skipped_groups` names the groups left out with `skip`; their chats were not imported);
- memories: `memory_added` added, `memory_same` already here, set-aside copies merged in step 5, and every copy still open (if the user chose to merge later, that `/memkit:review` in a new session will take them up);
- what happened to `CLAUDE.md`;
- the cleanup setting (step 7) and any warning from step 8;
- every file you created or changed, and every backup made: if `backup_dir` is not empty, the import itself backed up the memory folder (before merging) or replaced chats into that folder; give its path;
- the level, in the exact words from the setup file's "Level" section;
- this, word for word: "Reopen an old chat with `claude --resume` from the folder it belongs to."
