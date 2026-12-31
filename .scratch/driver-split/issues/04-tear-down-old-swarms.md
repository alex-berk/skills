# Tear down the swarms with old names

Status: ready-for-human

Blocked by: 01

Phase: 2, new logic. Needed before phase 2 is merged, not before it is built.

After phase 2, the skill no longer recognises folders named `swarm-12`, so leftover servers and worktrees of an old
swarm would go unnoticed.

## Steps

1. Look for old swarms: `ls -d ~/workspace/*/.claude/worktrees/swarm-*`, and the same wherever else you keep projects.
2. For each ticket without a done mark, look for unfinished work first: uncommitted files, commits that aren't in the
   base, and a pull request that was closed without merging.
3. Run `/swarm-tickets teardown` in each project.

## How to check it

- The command in step 1 finds nothing, or only worktrees you chose to keep. Those must be cleaned up by hand later.
