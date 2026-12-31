# Make `list` work with several Rex sessions open

Status: ready-for-agent

Phase: 1, split. Merge this into `main` on its own, because 04 needs it in the live skill.

With two Rex sessions open, `swarm.sh list` run from outside Rex stops at "Tabs" with
`rex window ls --json requires one session`. It exits with 2 and never lists programs or containers,
which teardown relies on.

## Wanted

- The "Tabs" part looks in every session and shows which one each tab is in.
- If Rex fails, it prints "tabs not checked" and carries on.
- Nothing else in `list` changes.

## Notes

- `rex window ls -A --json` fails with the same error. `rex window ls -s <session> --json` for each ID from
  `rex session ls -q` works.
- The driver's `list` in 02 reuses this loop.
- Tab names don't include the project, so swarms in two projects still show each other's tabs. 02 fixes that.

## How to check it

- With two sessions open and a tab named `swarm test` in one of them, run `list` from outside Rex. It shows the
  tab with its session and reaches "Containers".
- Run it with a `rex` that always fails first on the `PATH`. It prints "tabs not checked" and reaches "Containers".
