# memkit

memkit is a plugin for Claude Code. It does two jobs.

1. It keeps a project's Claude memory in a folder inside the project, `.claude/memory/`, sorted into areas you approve.
2. It packs that memory and the project's Claude Code chats into one file. You copy the file to another of your own devices (macOS, or Windows under Git Bash) and carry on your old chats there.

It is for you if you use Claude Code on more than one device, or want your project memory in one tidy place. It is not a sync service and it does not share anything with other people.

memkit works in Claude Code only: the terminal, the IDE extensions and the desktop app's Code tab. Its commands run a shell script on your own computer and work on the files Claude Code keeps there. In claude.ai chat and in Cowork there are no such files to work on, so the commands cannot do their job there.

## Install

You need Claude Code. Pick one way.

From GitHub, inside a session (Claude Code 2.1.275 or later):

    /plugin install memkit --marketplace CRTOsp3ck/memkit

From GitHub, in your shell:

    claude plugin marketplace add CRTOsp3ck/memkit
    claude plugin install memkit@memkit

From a local folder (use a full path):

    claude plugin marketplace add ~/tools/memkit
    claude plugin install memkit@memkit

Try it for one session only, with no install:

    claude --plugin-dir ~/tools/memkit

After an install, start a new session (or run `/reload-plugins`; the docs say "start a new session, or run `/reload-plugins` in a session that's already open"). Type `/memkit:` and the four commands appear.

## The commands

Start Claude in the project root, for example `~/work/my-game`. Your home folder itself cannot be a project.

Claude Code may ask you to allow commands that run `scripts/memkit.sh`, and to allow reading old memory files and writing `.claude/settings.local.json`. These prompts are expected, and each shows the exact command or file.

- `/memkit:setup` sorts the project's old memories into areas and points Claude at them. It asks you to approve the area map, and each change to `CLAUDE.md`. Old memories are copied, not moved. On a new project, setup is two short runs with a new session between them: the first puts the memory folder and pointers in place, because Claude Code lets memkit write memory files without asking each time only in a session that started with the pointer already there. Example: `/memkit:setup`
- `/memkit:export` packs memory, `CLAUDE.md` and chats into one `.tar.gz` file, by default in the folder above the project. Chats started inside the project folder, and chats an earlier import brought in, are packed. Chats started somewhere else (your home folder, say) that also worked in the project are packed only if you say so, because they can hold work on other projects. Export asks before it puts the pack inside the project or inside a git repository. Example: `/memkit:export --since 2026-01-01`
- `/memkit:import` unpacks a pack from another device into this project. Run it from the project root on the new device. Example: `/memkit:import ~/Downloads/my-game-memkit-20261226-101500.tar.gz`
- `/memkit:review` lists the repairs the index files need and makes them on your yes, then goes through memories one by one: keep, update or archive. Example: `/memkit:review promo`

Moving a project to a second device:

1. On the first device: `/memkit:setup` (twice on a new project, as above), then `/memkit:export`.
2. Copy the pack file to the second device yourself (USB stick, cable, or a cloud drive only you can open).
3. Put the project there (for example `git clone`). Start Claude once in its root, then exit.
4. Install memkit there. Start Claude in the root and run `/memkit:import <pack>`.
5. Run `/memkit:setup`. Reopen an old chat with `claude --resume` from the folder it belongs to.

## What your device allows

Each device lands on the highest level it allows. Setup and import tell you which one.

| Level | The device allows | What works |
|---|---|---|
| Full | The plugin installs and the memory setting is honoured. | Everything. |
| Chats plus read-only memory | The plugin installs, but the memory setting is blocked or ignored. | Chats pack, unpack and reopen. The memory folder travels and sits in the project, and `CLAUDE.md` points at it so Claude can read it. New memories still go to Claude's own hidden folder until setup sorts them in. |
| Script only | The plugin cannot be installed. | You run the script by hand. Chats pack, unpack and reopen. Memory files are copied. Same-name files that differ are set aside as `.incoming.md` for a later merge on a device with the plugin. |

## Script only

The script needs bash (and git, only for the exclude step below). From a copy of this repository:

    bash scripts/memkit.sh export ~/work/my-game --out ~/Desktop
    bash scripts/memkit.sh import ~/Desktop/my-game-memkit-20261226-101500.tar.gz ~/work/my-game

Nothing here is kept out of git for you. If the project root is a git repo, or a folder inside one, run this once before the import (safe to repeat):

    bash scripts/memkit.sh git-exclude ~/work/my-game .claude/memory/ .claude/memkit.local .claude/memkit-backups/ .claude/settings.local.json

Backups can hold older chat copies, so do not skip it.

Export leaves out chats that were started outside the project folder, and says how many on screen. Add `--include-outside` to pack those of them that worked in the project. Chats in the project's chat folders that were neither started in the project nor brought in by import are left out too; `--extra <hidden-folder>` packs a chat folder whole. Export refuses the home folder as the project.

Import finds the chat folder that holds a chat started in the project root (if there is none, it tries the folder name Claude Code would use), so Claude must have been started once in the project root on that device. If not, the script says "Start Claude once in <root>, exit, and run the import again." Do that and run it again. If several chat folders hold chats started there, import stops and names them; run it again with `--session-id <id>`, the file name (without `.jsonl`) of a chat started in the root. If the pack came from a different project, import stops; add `--other-project-ok` only if you mean it.

Import prints `cleanup_period` (the days from your user `settings.json`, 30 if unset) and `cleanup_risk` (how many imported chats are already older than that). Claude Code deletes chats older than that when it starts, so those chats may vanish. If you want to keep them, raise `cleanupPeriodDays` in your user `settings.json` yourself. The script never changes it.

## What it runs, reads and writes

Everything memkit does happens on your own computer.

**Runs.** One bash script, `scripts/memkit.sh`, with the files in `scripts/lib/`. Claude runs it when you use a memkit command, and Claude Code shows you each command. The script calls only standard tools such as `tar`, `find`, `grep`, `sed`, `awk`, `sort`, `cmp` and `git` (and `cygpath` on Windows). It removes only files it made itself in that run: temporary files, or a pack that failed part-way. There are no hooks, no MCP servers and no background jobs. Nothing is downloaded or installed.

**Network.** None. No part of memkit opens a network connection or sends anything anywhere.

**Reads.**

- This project's chat files in Claude Code's own chat store (`~/.claude/projects/`, or the folder `CLAUDE_CONFIG_DIR` names). memkit reads the folder names written in each chat to tell which chats belong to the project, and export copies those chats into the pack.
- This project's old memory files in that same store, so setup can copy them into the project.
- The project's `CLAUDE.md`, `.claude/memory/` and `.claude/settings.local.json`.
- Two values in your user `settings.json`, read only: `cleanupPeriodDays` and `blockReadsOutsideWorkingDirectories`.

**Writes.**

- In the project: `.claude/memory/`, `.claude/memkit.local`, `.claude/memkit-backups/`, and set-aside copies (see Where things live).
- `CLAUDE.md` in the project root. Each change is shown to you first.
- `.claude/settings.local.json` in the project, in its child repos, and in sub-folders you name: the key `autoMemoryDirectory`, which tells Claude Code to keep this project's memory in `.claude/memory/`. Setup lists these files and waits for your yes.
- `.git/info/exclude` in the repository that holds the project, so the files above stay out of git.
- The pack file, where you say.
- On import: the pack's chats, into this project's folder in Claude Code's chat store, and a `-conflicts` folder next to the pack when chats differ on both devices.

**Settings it may ask to change.** Two, each only after it shows you the exact change and you say yes:

- `permissions.additionalDirectories` in a child repo's `.claude/settings.local.json`, to add the project's memory folder. This lets a session started in the child repo read the project memory.
- `cleanupPeriodDays` in your user `settings.json`, during import, so Claude Code does not delete old imported chats.

memkit changes no other setting, and none without your yes.

## Privacy

This pack holds your Claude account id, your organisation id, and everything pasted into these chats. Keep it on your own devices. Do not share it.

Moving chats between a work device and a personal one is your call, under your employer's rules. The pack is not encrypted. `/memkit:export` asks before it puts a pack inside the project folder.

memkit collects nothing and sends nothing. See [PRIVACY.md](PRIVACY.md).

## What it will never do

- Delete a memory or a chat.
- Touch a `.gitignore`.
- Change a setting without your yes.
- Upload or share a pack. Moving it is your job.

## Where things live

- `.claude/memory/`: the project memory, in areas, each with an `INDEX.md`.
- `.claude/memkit.local`: this device's record: the project id, what has been sorted in, review dates, the chat folders import wrote, and the chats it imported.
- `.claude/memkit-backups/`: copies made before any change, and set-aside copies once they are merged.
- Set-aside copies (`*.incoming.md` in the memory folder, `CLAUDE.md.incoming` or `CLAUDE.md.2.incoming` and so on in the project root) stay where they are until they are merged; only then do they move to the backups folder.

The plugin commands keep these out of git for you, through git's own exclude file (`.git/info/exclude`, in the repository that holds the project), so nothing is committed or changed for other people. Setup also writes a pointer into `.claude/settings.local.json`, which is excluded the same way. The script-only commands do not do this; see Script only above.

## Known limits

- A session started in a sub-folder that is not a git repo gets no pointer and keeps using Claude's own hidden memory. Setup lets you name extra sub-folders to point.
- Chats that differ on both devices are set aside, not merged. You keep your local copy, and import puts the pack's copy in a folder named like the pack without `.tar.gz`, plus `-conflicts`, next to the pack. That folder holds chat text and sits outside the project: keep it private, and delete it by hand when done.
- No encryption. See the warning above.
- Review dates are kept per device, so a memory reviewed on one device may be offered again on another.
- Memories are matched by file name. Two different memories with one name in different areas count as the same memory when sorting in or merging.
- Export goes by the folder each chat was started in, read from the chat itself, never by the chat folder's name. Claude Code turns `ws-b` and `ws/b` (and, on Mac and Windows, `WS-b` too) into one chat folder name, so their chats can share one folder. Export leaves out every chat there that was not started in the project and not brought in by import, and says how many; any of them that also worked in the project are packed only if you say so. In such a shared folder, chats with no folder in them at all are left out too, because nobody can tell whose they are, and setup does not sort in that folder's old memories.
- A session started through a symlink that points at a folder inside the project (not at the project folder itself) is judged as started outside it, so its chats are left out. They are counted, and packed with your yes, only if they also worked in the project by its real path.
- Reopening chats under a different Claude account has not been tested.
- Windows has not been tested yet beyond what the test suite covers on macOS bash 3.2. The Windows trial is not yet recorded.
- Claude Code deletes chats older than `cleanupPeriodDays` (30 by default) when it starts. This can silently remove imported old chats. Import warns you; see Script only.
- Nothing is ever deleted by memkit. Backups, and set-aside copies once merged, collect in `.claude/memkit-backups/`; set-aside chat copies go in the `-conflicts` folder above. Clear them by hand when you wish.
- Old hidden memories are sorted in once. Edits made later to an old hidden memory that was already sorted in do not come across.
- Importing the same pack again after you merged its set-aside copies by hand sets those copies aside again.
- The pack holds the export session's own chat only up to the moment of packing.
- The home folder cannot be a project: every chat on the device would count as its chats.
- A project inside a larger git repository is kept out of that repository's commits through the repository's exclude file, not a `.gitignore`.

## Help and problems

Report a problem or ask a question at https://github.com/CRTOsp3ck/memkit/issues. Do not attach a pack or paste chat text there: both can hold private data.

## Tests

    bash tests/run.sh
