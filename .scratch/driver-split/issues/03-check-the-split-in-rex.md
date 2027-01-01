# Check the split with a real Rex swarm

Status: ready-for-human

Blocked by: 02, 04

Phase: 1, split. Phase 2 starts only after this passes.

## Steps

1. Make a throwaway git repo with two small tickets, 02 blocked by 01. It needs no remote.
2. In a Rex tab in that repo, run `claude --plugin-dir <worktree of the branch>` and then
   `/alex-berk:swarm-tickets 01 02`. This leaves the live `/swarm-tickets` alone.
3. Approve 01 from the main window, and ask for one change on 02 before approving it.
4. Run `/alex-berk:swarm-tickets teardown`.

## How to check it

- Both tabs open in the background, in the session you launched from. The focus doesn't move.
- Tabs and folders have the old names: `swarm 01 …` and `swarm-01`.
- 02 says it is waiting for 01, and starts within 15 seconds after 01 is merged.
- The approval and the change request each arrive as one submitted message, in the right tab.
- Before teardown, with a second Rex session open, `list` run from outside Rex shows both tabs and reaches
  "Containers".
- After teardown there are no tabs, worktrees, branches or done marks left. The records in `.git/swarm` stay until 06.

## Afterwards

Check that no swarm was started with the old version since 04, then merge phase 1 into `main`. It is live at once, so start a new Claude session and run `/swarm-tickets` with no arguments
in a project with tickets. It should show the survey.

Not covered: pull requests, a remote, Docker containers, and any other machine or OS.
