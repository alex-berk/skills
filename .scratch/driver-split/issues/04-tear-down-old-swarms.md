# Tear down the old swarms

Status: ready-for-human

Blocked by: 01, merged into `main`

Phase: 1, split. Needed before phase 1 is merged. 02 can be built at the same time.

After phase 1, the skill can't find tabs that were opened before it. After phase 2, it no longer recognises folders named `swarm-12`, so leftover servers and worktrees of an old
swarm would go unnoticed.

## Steps

1. Look for old swarms: `ls -d ~/workspace/*/.claude/worktrees/swarm-*`, and the same wherever else you keep projects.
2. For each ticket without a done mark, look for unfinished work first: uncommitted files, commits that aren't in the
   base, and a pull request that was closed without merging.
3. Run `/swarm-tickets teardown` in each project.

## How to check it

- The command in step 1 finds nothing, or only worktrees you chose to keep. Those must be cleaned up by hand later.
