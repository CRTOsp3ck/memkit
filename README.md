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

After an install, start a new session (or run `/reload-plugins`). Type `/memkit:` and the four commands appear.

## The commands

Start Claude in the project root, for example `~/work/my-game`.

- `/memkit:setup` sorts the project's old memories into areas and points Claude at them. It asks you to approve the area map, and each change to `CLAUDE.md`. Old memories are copied, not moved. Example: `/memkit:setup`
- `/memkit:export` packs memory, `CLAUDE.md` and chats into one `.tar.gz` file, by default in the folder above the project. Example: `/memkit:export --since 2026-01-01`
- `/memkit:import` unpacks a pack from another device into this project. Run it from the project root on the new device. Example: `/memkit:import ~/Downloads/my-game-memkit-20261226-101500.tar.gz`
- `/memkit:review` repairs the index files, then goes through memories one by one: keep, update or archive. Example: `/memkit:review promo`

Moving a project to a second device:

1. On the first device: `/memkit:setup`, then `/memkit:export`.
2. Copy the pack file to the second device yourself (USB stick, cable, your own cloud drive).
3. Put the project there (for example `git clone`). Start Claude once in its root, then exit.
4. Install memkit there. Start Claude in the root and run `/memkit:import <pack>`.
5. Run `/memkit:setup`, then `claude --resume` to open an old chat.

## What your device allows

Each device lands on the highest level it allows. Setup and import tell you which one.

| Level | The device allows | What works |
|---|---|---|
| Full | The plugin installs and the memory setting is honoured. | Everything. |
| Chats plus read-only memory | The plugin installs, but the memory setting is blocked or ignored. | Chats pack, unpack and reopen. The memory folder travels and sits in the project, and `CLAUDE.md` points at it so Claude can read it. New memories still go to Claude's own hidden folder until setup sorts them in. |
| Script only | The plugin cannot be installed. | You run the script by hand. Chats pack, unpack and reopen. Memory files are copied. Same-name files that differ are set aside as `.incoming.md` for a later merge on a device with the plugin. |

## Script only

The script needs bash and git. From a copy of this repository:

    bash scripts/memkit.sh export ~/work/my-game --out ~/Desktop
    bash scripts/memkit.sh import ~/Desktop/my-game-memkit-20261226-101500.tar.gz ~/work/my-game

Import finds the chat folder by name, so Claude must have been started once in the project root on that device. If not, the script says "Start Claude once in <root>, exit, and run the import again." Do that and run it again. If the pack came from a different project, import stops; add `--other-project-ok` only if you mean it.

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
- `.claude/memkit.local`: this device's record (review dates, what has been sorted in).
- `.claude/memkit-backups/`: copies made before any change, and set-aside copies.

These are kept out of git through `.git/info/exclude`, so nothing is committed or changed for other people. Setup also writes a pointer into `.claude/settings.local.json`, which is excluded the same way.

## Known limits

- A session started in a sub-folder that is not a git repo gets no pointer and keeps using Claude's own hidden memory. Setup lets you name extra sub-folders to point.
- Chats that differ on both devices are set aside, not merged. You keep both.
- No encryption. See the warning above.
- Review dates are kept per device, so a memory reviewed on one device may be offered again on another.
- Memories are matched by file name. Two different memories with one name in different areas count as the same memory when sorting in or merging.
- Reopening chats under a different Claude account has not been tested.
- Windows has not been tested yet beyond what the test suite covers on macOS bash 3.2. The Windows trial is not yet recorded.
- Nothing is ever deleted. Set-aside copies and backups collect in `.claude/memkit-backups/`. Clear them by hand when you wish.

## Tests

    bash tests/run.sh
