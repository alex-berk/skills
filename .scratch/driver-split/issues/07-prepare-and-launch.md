# Split `start` into `prepare` and `launch`

Status: ready-for-agent

Blocked by: 06

Phase: 2, new logic

Nothing changes for Rex users. A driver for the Claude Code chat panel will need the two steps apart, because the panel
can't run a script inside its tab.

## Wanted

- `prepare ID` waits for the blockers and creates the worktree.
- `launch ID` runs `claude` in that worktree with the ticket's prompt.
- `start ID` runs one after the other, and is what the Rex tab runs.
- The record also holds the branch, base and blockers, so each command needs only the ticket ID.

## How to check it

With the fake driver and a fake `claude`:

- `prepare 12` leaves a worktree on the right branch, and `claude` wasn't run.
- `launch 12` then runs `claude` in that folder with the prompt from `12.md`.
- `launch 12` without a worktree fails with a clear message.
- `start 12` gives the same result as both together.
