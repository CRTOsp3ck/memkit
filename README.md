# memkit

memkit is a plugin for Claude Code. It does two jobs.

1. It keeps a project's Claude memory in a folder inside the project, `.claude/memory/`, sorted into areas you approve.
2. It packs that memory and the project's Claude Code chats into one file. You copy the file to another of your own devices (macOS, or Windows under Git Bash) and carry on your old chats there.

It is for you if you use Claude Code on more than one device, or want your project memory in one tidy place. It is not a sync service and it does not share anything with other people.

## Install

You need Claude Code. Pick one way.

From a git URL:

    claude plugin marketplace add <git-url-of-this-repo>
    claude plugin install memkit@memkit

From a local folder (use a full path):

    claude plugin marketplace add ~/tools/memkit
    claude plugin install memkit@memkit

Try it for one session only, with no install:

    claude --plugin-dir ~/tools/memkit

After an install, start a new session (or run `/reload-plugins`; the docs say "start a new session, or run `/reload-plugins` in a session that's already open"). Type `/memkit:` and the four commands appear.

## The commands

Start Claude in the project root, for example `~/work/my-game`.

Claude Code may ask you to allow commands that run `scripts/memkit.sh`, and to allow reading old memory files and writing `.claude/settings.local.json`. These prompts are expected, and each shows the exact command or file.

- `/memkit:setup` sorts the project's old memories into areas and points Claude at them. It asks you to approve the area map, and each change to `CLAUDE.md`. Old memories are copied, not moved. On a new project, setup is two short runs with a new session between them: the first puts the memory folder and pointers in place, because Claude Code lets memkit write memory files without asking each time only in a session that started with the pointer already there. Example: `/memkit:setup`
- `/memkit:export` packs memory, `CLAUDE.md` and chats into one `.tar.gz` file, by default in the folder above the project. Chats started inside the project folder are packed. Chats started somewhere else (your home folder, say) that also worked in the project are packed only if you say so, because they can hold work on other projects. Example: `/memkit:export --since 2026-01-01`
- `/memkit:import` unpacks a pack from another device into this project. Run it from the project root on the new device. Example: `/memkit:import ~/Downloads/my-game-memkit-20261226-101500.tar.gz`
- `/memkit:review` repairs the index files, then goes through memories one by one: keep, update or archive. Example: `/memkit:review promo`

Moving a project to a second device:

1. On the first device: `/memkit:setup` (twice on a new project, as above), then `/memkit:export`.
2. Copy the pack file to the second device yourself (USB stick, cable, your own cloud drive).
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

Nothing here is kept out of git for you. If the project root is a git repo, run this once before the import (safe to repeat):

    bash scripts/memkit.sh git-exclude ~/work/my-game .claude/memory/ .claude/memkit.local .claude/memkit-backups/ .claude/settings.local.json

Backups can hold older chat copies, so do not skip it.

Export leaves out chats that were started outside the project folder, and says how many on screen. Add `--include-outside` to pack those of them that worked in the project.

Import finds the chat folder by name, so Claude must have been started once in the project root on that device. If not, the script says "Start Claude once in <root>, exit, and run the import again." Do that and run it again. If the pack came from a different project, import stops; add `--other-project-ok` only if you mean it.

Import prints `cleanup_period` (the days from your user `settings.json`, 30 if unset) and `cleanup_risk` (how many imported chats are already older than that). Claude Code deletes chats older than that when it starts, so those chats may vanish. If you want to keep them, raise `cleanupPeriodDays` in your user `settings.json` yourself. The script never changes it.

## Privacy

This pack holds your Claude account id, your organisation id, and everything pasted into these chats. Keep it on your own devices. Do not share it.

Moving chats between a work device and a personal one is your call, under your employer's rules. The pack is not encrypted. `/memkit:export` asks before it puts a pack inside the project folder.

## What it will never do

- Delete a memory or a chat.
- Touch a `.gitignore`.
- Change a setting without your yes.
- Upload or share a pack. Moving it is your job.

## Where things live

- `.claude/memory/`: the project memory, in areas, each with an `INDEX.md`.
- `.claude/memkit.local`: this device's record: the project id, what has been sorted in, review dates, the chat folders import wrote, and the chats it imported.
- `.claude/memkit-backups/`: copies made before any change, and set-aside copies.

The plugin commands keep these out of git for you, through `.git/info/exclude`, so nothing is committed or changed for other people. Setup also writes a pointer into `.claude/settings.local.json`, which is excluded the same way. The script-only commands do not do this; see Script only above.

## Known limits

- A session started in a sub-folder that is not a git repo gets no pointer and keeps using Claude's own hidden memory. Setup lets you name extra sub-folders to point.
- Chats that differ on both devices are set aside, not merged. You keep your local copy, and import puts the pack's copy in a folder named like the pack without `.tar.gz`, plus `-conflicts`, next to the pack. That folder holds chat text and sits outside the project: keep it private, and delete it by hand when done.
- No encryption. See the warning above.
- Review dates are kept per device, so a memory reviewed on one device may be offered again on another.
- Memories are matched by file name. Two different memories with one name in different areas count as the same memory when sorting in or merging.
- Export goes by the folder each chat was started in. Claude Code turns `ws-b` and `ws/b` (and, on Mac and Windows, `WS-b` too) into one chat folder name, so their chats share one folder. Export leaves out the chats started in the look-alike folder and says how many; any of them that also worked in the project are packed only if you say so. In such a shared folder, chats with no folder in them at all are left out too, because nobody can tell whose they are.
- To spot look-alikes, memkit rebuilds Claude Code's folder name from a path. For a very long path, or letters outside A to Z, the rebuilt name may differ, and a look-alike may then go unnoticed.
- A session started through a symlink that points at a folder inside the project (not at the project folder itself) is judged as started outside it, so its chats are left out. They are counted, and packed with your yes, only if they also worked in the project by its real path.
- Reopening chats under a different Claude account has not been tested.
- Windows has not been tested yet beyond what the test suite covers on macOS bash 3.2. The Windows trial is not yet recorded.
- Claude Code deletes chats older than `cleanupPeriodDays` (30 by default) when it starts. This can silently remove imported old chats. Import warns you; see Script only.
- Nothing is ever deleted by memkit. Backups and set-aside memory copies collect in `.claude/memkit-backups/`; set-aside chat copies go in the `-conflicts` folder above. Clear them by hand when you wish.

## Tests

    bash tests/run.sh
