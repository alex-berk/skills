# Script the setup and the final check of a real Rex run

Status: ready-for-agent

Blocked by: nothing

The tests use a fake driver, so bigger changes need a swarm in real Rex. That found problems that the tests couldn't, but
the throwaway repo, its tickets and the check for leftovers were written again by hand for each of four runs.

## Wanted

A script, `skills/swarm-tickets/tests/rex-check.sh`, with two commands:

- **`setup DIR`** creates a git repo in DIR, which must not exist yet. It has a small test script, a `CLAUDE.md` with the
  ticket format, and three small tickets: 01, 02 that can be built at the same time, and 03 blocked by 01, with a title
  that isn't in English. It prints the next steps: how to start Claude with the skill from this worktree, what to approve
  where, and what to watch for.
- **`verify DIR`** runs after the swarm and names everything left over: recorded tabs, worktrees, ticket branches, done
  marks, `.git/swarm`, and programs or containers from a worktree. It also runs the repo's test script. It exits with an
  error if anything is left or fails, and changes nothing.

## Out of scope

- Starting the swarm or approving tickets. The script never types into a tab.
- A GitHub remote and Docker in the throwaway repo. Add them when a ticket needs them.

## How to check it

- `setup` refuses a folder that exists. In a new one, its test script passes and the repo is clean.
- After a real swarm with teardown, `verify` passes. With a worktree, a branch or a done mark left behind, it fails and
  names it.
