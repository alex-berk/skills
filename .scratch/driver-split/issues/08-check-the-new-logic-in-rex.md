# Check the new logic with a real Rex swarm

Status: ready-for-human

Blocked by: 07

Phase: 2, new logic. Merge phase 2 into `main` only after this passes.

## Steps

Run the swarm from 03 again, the same way, with one title that isn't in English. Also:

1. While 02 waits for 01, ask for 02 to be opened again.
2. While a ticket is in review, run `swarm.sh forget`.
3. Ask for a change in words that span two lines.

## How to check it

- Everything in 03 holds, except that tabs and folders now have the new names.
- The second `open` and the `forget` refuse, and the message says why.
- The two-line change arrives as one message.
- If 10 is merged, each approved ticket is torn down without running teardown.
- After teardown, `forget` works and `.git/swarm` is gone.
- Before the merge, `ls -d ~/workspace/*/.claude/worktrees/swarm-*` finds no swarm started since 04.
- After the merge, `/swarm-tickets` in a new Claude session shows the survey.
