# Skip the tests when only docs or tickets change

Status: ready-for-agent

Blocked by: nothing

The GitHub Actions job runs for every pull request and every push to `main`, also when only a ticket or the README changes.
It needs a macOS runner, and on the day it was added, three runs were lost because none was free.

## Wanted

- The macOS job is skipped if every changed file is one that the tests and `shellcheck` don't read: `*.md` files anywhere,
  and anything in `.scratch/`.
- It runs for every other change, such as scripts, tests, drivers, the workflow itself, and any kind of file not named here.
  A new folder is then tested until someone excludes it.
- If the changed files can't be determined, it runs.
- The same rule applies to pull requests and to pushes to `main`.

## Notes

- Don't use `paths` or `paths-ignore` on the workflow. Its check would then never report, and would block the merge once it is
  required. Use a small first job on Linux that compares the files, and an `if` on the macOS job. According to GitHub, a job
  skipped by its `if` counts as passed for a required check. Confirm that in GitHub's docs.
- This replaces "no path filter" from 15. Update the comment in the workflow.
- For a pull request, compare with the base it goes into, so that all its commits count and not only the last one.
- `SKILL.md` and `agent.md` are skipped too, because no test reads them. Check that this is still true.
- Prefer a few lines of `git diff` over a third-party action.

## How to check it

On temporary pull requests, or temporary commits on the ticket's own one. Remove them before the review:

- Only a ticket and `README.md` changed: the macOS job is skipped, and the pull request can be merged.
- A script changed: it runs. The same with a script and a ticket together.
- A script changed in the first commit and only a ticket in the second: it still runs.
- A new file of another kind, such as `skills/x/config.json`: it runs.

