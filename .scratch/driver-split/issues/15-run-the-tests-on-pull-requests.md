# Run the tests on every pull request

Status: ready-for-agent

Blocked by: nothing

`tests/test.sh` runs only when someone remembers to. `main` accepts changes only through a pull request, but no check has
to pass. `shellcheck` isn't installed on the user's Mac, so it has never run on these scripts.

## Wanted

- One GitHub Actions job on macOS, for every pull request and every push to `main`. It runs `bash -n` and `shellcheck` on
  every `.sh` file in the repo, and `skills/swarm-tickets/tests/test.sh`.
- It has read-only permissions and no path filter, because a required check that is skipped blocks the merge.
- Problems that `shellcheck` finds are fixed, or ignored on that line with the reason. Behaviour doesn't change.

## Afterwards, with the user's OK

Once the job has passed on `main`, add it as a required check to the rule "Pull requests only on main". The agent doesn't
change repo settings by itself.

## Notes

- macOS, because the scripts are used there, with its bash 3.2 and `osascript`.
- The tests use fakes for Rex, `claude` and Docker. Check that none of them needs something that the runner lacks.

## How to check it

- The job passes on the ticket's own pull request, and its log ends with "All passed". Look for a "Not tested" line, which
  the tests print if `osascript` is missing.
- A temporary commit that breaks a test makes the job fail. Remove it before the review.
