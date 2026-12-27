# Memory map

Every memory goes in exactly one area folder below, as one file, with one line for it in that area's `INDEX.md`.
Pick the area by matching the files you are working on, or the memory's topic, against the last column.

## Areas

| Area | What belongs | Files or topics that mean you are in this area |
|---|---|---|
| `working-rules` | How the user wants work done in this project: process, style, things to always or never do | Any task; the user correcting how you work |

## Dated memories

A memory about an event that will go stale (a cutover, an outage, a site being offline, a deadline) carries this line in its body, never in its frontmatter (Claude Code rewrites frontmatter), on a line of its own with nothing before it:

```text
**Review by:** YYYY-MM-DD
```

Use the date after which the memory should be checked again. If you do not know it, ask the user when it will not interrupt the task.

## Unsorted

If a memory fits no area, save it in `unsorted/` and add its line to `unsorted/INDEX.md`. Then, when it will not interrupt the task, ask the user whether to add a new area to this map. Never hold up work to file a memory.

`archive/` holds retired memories. Never save a new memory there.
