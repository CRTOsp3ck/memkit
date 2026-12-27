# memkit privacy

memkit runs only on your own computer. This page says what it does with your data.

## What memkit collects

Nothing. memkit has no account, no analytics and no telemetry. The people who make memkit receive no data from it.

## What memkit sends

Nothing. No part of memkit opens a network connection. You can check this: the whole plugin is the plain shell scripts in `scripts/` and the instructions in `skills/`.

## What memkit handles on your device

Only when you run a memkit command, and only for the project you run it in:

- that project's Claude Code chats;
- that project's Claude memory files and its `CLAUDE.md`;
- a few Claude Code settings, listed in the README under "What it runs, reads and writes".

It reads these from your project folder and from Claude Code's own folders on your device, and writes only to those places and to the pack file you ask for.

## Packs

`/memkit:export` makes one pack file. It holds your Claude account id, your organisation id, and everything pasted into the packed chats. The pack is not encrypted. memkit never uploads or shares it. Moving it to another device is your job, and keeping it private is too.

## How long data is kept

memkit keeps nothing of its own. The files it writes (memory, backups, packs, set-aside copies) stay on your device until you delete them. memkit never deletes a memory or a chat.

## Problem reports

If you open an issue at https://github.com/CRTOsp3ck/memkit/issues, what you write there is public and is held by GitHub under GitHub's own terms. Do not attach a pack or paste chat text.

## Changes to this page

Changes show in this file's history in the repository.
