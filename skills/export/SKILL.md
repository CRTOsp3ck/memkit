---
name: export
description: Pack this project's memory, CLAUDE.md and chats into one file, to carry to another device.
argument-hint: [--since YYYY-MM-DD] [--out dir]
disable-model-invocation: true
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" *)
---

# memkit export

This makes one pack file (`.tar.gz`) holding the project's memory folder, the root `CLAUDE.md`, and every chat started in the project folder or a folder inside it (such as a child repo). Chats started in another folder that also worked in this project go in only if the user says so. `/memkit:import` unpacks it on the other device. The project packed is the one this session belongs to; step 1 finds its root. Follow the steps in order. Where a step says **STOP**, end your turn and wait for the user's answer.

## Names used below

- `<start>`: `${CLAUDE_PROJECT_DIR}`, the folder this session started in.
- `<root>`: the project root (step 1), as an absolute path with no trailing slash.
- `<projects>`: what `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" projects-dir` prints. Claude Code's hidden chat folders are inside it.

## Rules for the whole run

- Run every script command exactly as written here, one command per Bash call: no `cd`, no pipes, no `&&`. Always quote paths.
- Never open, read or print a chat file. You need only the script's output.
- If a script command is refused, stop and tell the user to start a new Claude session at the project root and run `/memkit:export` there.

**Never:**

- delete, move or change anything under `<projects>` (the script only reads it);
- create, change or delete any `.gitignore`;
- change any user setting;
- write over an existing file in `<root>/.claude/memory`;
- upload, send or share the pack, or offer to. Moving it to the other device is the user's job.

## 1. Project root and options

Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" find-root "${CLAUDE_PROJECT_DIR}"`. It prints four lines: `root=<path>`, `start=<path>` (this session's start folder), `source=pointer` or `source=start`, and `start_in_root=yes` or `start_in_root=no` (whether the start folder is the root or inside it). `<root>` is the `root` value. Then, by its lines:

- `<root>` is `<start>`: go on below.
- `<root>` is not `<start>`, and `start_in_root=yes`: tell the user: "This session was started in `<start>`, a folder inside the project at `<root>`; the pack will hold the whole project at `<root>`: its memory, `CLAUDE.md` and chats." Ask for a clear yes to pack `<root>`.
- `<root>` is not `<start>`, and `start_in_root=no`: tell the user: "This session was started in `<start>`; its settings name the memory of the project at `<root>`." Then ask which folder is the project to pack: `<root>`, or `<start>`, the folder this session was started in. Say that the pack will hold that folder's memory, `CLAUDE.md` and chats.

> **STOP** (only if `<root>` is not `<start>`). Then, by the answer:
> - a clear yes to `<root>`: go on with `<root>`.
> - only when you asked which folder is the project, `<start>`: use `<start>` as `<root>` from here on, and go on.
> - anything else, or no clear answer: end the run; nothing was written.

The arguments given to this command (they may be empty): "$ARGUMENTS".

- Pass on only `--since YYYY-MM-DD` and `--out <dir>`, each value in quotes.
- Anything else in the arguments is the user's own words, not an option: read it as part of their request (see step 3).

The folder the pack goes in:

- no `--out`: the folder above `<root>`;
- `--out` that is `~` or starts with `~/`: pass it as given; the script reads `~` as the home folder;
- any other `--out` that starts with `~` (such as `~someone/x`): the script refuses it; ask the user for the folder as a full path;
- a relative `--out`: take it from `<start>` and pass the absolute path;
- an absolute `--out`: as given.

If that folder is `<root>` or inside it (for a `~` path, that happens only if `<root>` is the home folder or a folder above it), tell the user: the pack is private (account ids and everything pasted into the chats), and a pack inside the project folder can be committed to git or synced by accident. Ask for another folder, or a clear yes to use this one.

> **STOP** (only if you asked the user for a folder above). Wait for a folder (check it the same way), or, for a folder inside `<root>`, a clear yes to use it.

## 2. Keep memkit files out of git

Export writes `<root>/.claude/memkit.local`. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" child-repos "<root>"`. If it prints a line `.` (`<root>` is itself a git repo), run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" git-exclude "<root>" .claude/settings.local.json .claude/memory/ .claude/memkit.local .claude/memkit-backups/`. It is safe to run again.

## 3. Chats from a moved folder (only if the user asked)

Do this step only if the user has said, here or earlier in this conversation, that some of the project's chats were made in a folder that has since been moved or renamed. Otherwise go to step 4.

1. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" projects-dir`, then `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" discover "<root>"`. Each row is a group (the folder relative to `<root>`; `.` is the root), a tab, a hidden folder name, a tab, and `all` or `part`. `all` rows are already included. `part` rows are folders of sessions started outside the project: step 4 deals with them, so do not pick them here.
2. Ask the user for the old path if they have not given it. A hidden folder's name is the folder's absolute path with every character that is not a letter or a digit turned into `-` (`/Users/me/old ws` becomes `-Users-me-old-ws`). List the folder names in `<projects>` with the Glob tool (names only; do not open anything) and pick those that match the old path or a folder inside it.
3. Show the user what `discover` found, the extra hidden folders you picked, and the group each should go into: `.` for chats of the old root, or the child repo's relative path for chats of an old child repo.

An `--extra` folder is packed whole: every chat in it goes in, whatever it was about. When you show the list, say so.

> **STOP.** Wait until the user confirms or corrects the list. Add one `--extra "<hidden folder>"` for each folder going into `.`, or `--extra "<hidden folder>=<group>"` for any other group.

## 4. Chats started outside the project

Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" outside-chats "<root>"`. Each row is a hidden folder name, a tab, and a count: chats in that hidden folder that were started outside `<root>` but did some work inside it. If it prints nothing, go to step 5.

If it prints rows, tell the user:

- how many chats in all were started outside this project folder but worked in it, and from which start folders. A hidden folder's name is the start folder's path with every character that is not a letter or a digit turned into `-`, so you cannot always undo it. Turn a name back into a path only as far as you are sure (for example, `-Users-me` is the home folder when the home folder is `/Users/me`); otherwise show the name as it is. If the name is that of `<root>` or a folder inside it, do not call it the start folder: those chats were started in another folder whose name turns into the same hidden folder name (for example `ws-b` next to `ws/b`); say that instead;
- that such a chat can also hold work on other projects, because it was started somewhere else;
- that they are left out of the pack unless the user says to include them. Only these chats would go in, not the other chats in those folders.

> **STOP.** Wait for the answer. Only on a clear yes, add `--include-outside` in step 5. Anything else, or no clear answer, means leave them out.

## 5. Make the pack

Run `"${CLAUDE_PLUGIN_ROOT}/scripts/memkit.sh" export "<root>"`, followed by the options from step 1, any `--extra` options from step 3, and `--include-outside` if the user said yes in step 4.

- **Exit 0:** stdout has `pack=<path>`, one `group=<group>`, a tab, a count line per group, `chats_total=<n>`, `memory_files=<n>`, `outside_chats=<n>`, `outside_included=yes` or `no`, and `foreign_chats=<n>`. Any `memkit: chat folder not found` or `memkit: skipped a symbolic link` line on stderr is a thing left out: report it. A `memkit: <n> chats that were started outside this project ...` line on stderr is expected when the user did not say yes in step 4. A `memkit: <n> chats in this project's chat folders were started in another folder ...` line goes with `foreign_chats`. If `pack` turns out to be inside `<root>` and the user did not agree to that in step 1, tell them plainly and ask them to move it out; do not move or delete it yourself.
- **Exit 2:** an option is wrong (the message says which). Tell the user and stop.
- **Any other exit:** show the message. No pack was written. Stop.

## 6. Report

Tell the user, briefly:

- the folder packed (`<root>`) and where the pack is (`pack`);
- the chats per group (`.` is the project root; other groups are child repos), `chats_total`, and `memory_files`; if `--since` was used, that only chats changed since that date are in it;
- `outside_chats`: how many chats were started outside this project folder but worked in it, and whether they were included (`outside_included`), even when the count is `0`;
- only if `foreign_chats` is above `0`: that many more chats in this project's chat folders were left out and are not in the pack. They were started in a different folder whose name looks the same once Claude Code turns it into a hidden folder name (such as `ws-b` next to `ws/b`, or the same name in other letter case), or they carry no folder at all in a chat folder shared with such a look-alike, so nobody can tell whose they are. They are not part of `outside_chats`; the two counts never overlap;
- anything left out (step 5);
- to carry it to the other device themselves and run `/memkit:import <pack>` in a Claude session started in the project root there;
- this warning, word for word: "This pack holds your Claude account id, your organisation id, and everything pasted into these chats. Keep it on your own devices. Do not share it."
- this, in one sentence: whether to move chats between a work device and a personal one is their call, under their employer's rules.
