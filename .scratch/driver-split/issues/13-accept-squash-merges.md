# Accept squash and rebase merges

Status: ready-for-agent

Blocked by: nothing

Phase: none. 12 also edits `swarm.sh`, and 11 and 12 also edit `agent.md`, so build them one after the other, or expect
small conflicts.

`swarm.sh done` checks that the branch's last commit is in the base. After a squash or rebase merge it isn't, so `done`
refuses, and the Builder has to set the done mark by hand with the `git update-ref` command that `done` prints. In a repo
that allows only squash merges, a Builder also stopped to ask how to merge.

## Wanted

- **`done ID`** also accepts a ticket whose pull request GitHub reports as merged, if all of these hold:
  - the pull request is for the ticket's branch and goes into its base,
  - its last commit is the worktree's last commit, so nothing was committed after the merge,
  - its merge commit is in the freshly fetched base.

  The done mark then points to that merge commit.
- **Otherwise it refuses** as it does today and prints the same command. That includes a missing or failing `gh`, and a
  repo without pull requests.
- **`agent.md`:** merge with a method that the repo allows. Use a merge commit if it is allowed, and otherwise the allowed
  one, without asking. Never change the repo's settings for it.
- **`SKILL.md`, teardown:** a ticket with a done mark from `done` counts as merged. `git branch -d` can refuse a squashed
  branch once its remote branch is gone. Use `git branch -D` only if the branch's last commit is the last commit of the
  merged pull request.

## Notes

- `gh pr list --head BRANCH --state merged --json headRefOid,mergeCommit,baseRefName` has all that is needed.
- The record holds the branch and the base. The base there is `origin/main`, and GitHub's is `main`.

## How to check it

With a fake `gh` on the `PATH`:

- A squash-merged ticket: `done` works, and the ticket waiting for it starts.
- One more commit in the worktree after the merge, a pull request that is closed but not merged, one into another base,
  and a `gh` that fails: `done` refuses each, and sets no mark.
- A normal merge commit works as before, also without `gh`.

In real Rex, in a throwaway GitHub repo that allows only squash merges: approve a ticket. It is merged and torn down
without a question, and nothing is left behind.
