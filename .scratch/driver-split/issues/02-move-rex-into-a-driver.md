# Move the Rex commands into a driver

Status: ready-for-agent

Blocked by: 01

Phase: 1, split

Only the structure changes here. Anything that behaves differently afterwards, apart from what is listed below, is a bug.

## Wanted

- `drivers/rex.sh` has `open`, `list`, `read`, `send` and `close`, as in the driver contract in `../spec.md`.
  It is the only file that runs `rex`.
- `swarm.sh` uses the driver at the path in `SWARM_DRIVER`, or its own `drivers/rex.sh`.
- `swarm.sh open` saves the tab ID in the ticket's record.
- New commands `swarm.sh read ID`, `send ID TEXT` and `close ID` look up that tab ID. `SKILL.md` uses them, with
  ticket IDs, instead of `rex` commands.
- `swarm.sh list` shows the recorded tickets whose tab is still open, instead of matching on tab names. It no longer
  shows the session. If the driver can't check, it still prints "tabs not checked" and carries on.
- `swarm.sh forget` deletes the done marks and prompt files as today, but leaves the records. Otherwise a ticket in
  review would lose its tab ID. In 06 it refuses in that case and deletes the records too.
- A test script and a fake driver in the repo cover today's behaviour: `open`, waiting for a blocker, `done`, `list`,
  `read`, `send`, `close` and `forget`.

## Out of scope

These stay exactly as they are until phase 2: the tab name `swarm 12 Dismiss failed`, the folder `swarm-12`, and when
`open`, `done` and `forget` refuse. `start` stays one step.

## Notes

- `rex window new --json` returns `window_id` and `block_ids`. Join them into one tab ID.
- `list` prints that same joined ID. Get the pairs from `rex window ls -s <session> --json` for each session.
- `read`, `send` and `close` work with the block or window ID alone, without a session.
- From outside Rex with several sessions open, `rex window new` fails with "session target default is ambiguous".
  `open` shows that error. That is intended.
- The tests also need a fake `claude` on the `PATH`, because `start` runs it.
- Tabs opened before this change have no record, so `list`, `read`, `send` and `close` can't find them. That is why 04
  comes before the merge.

## How to check it

- The test script passes, without Rex running.
- With a ticket in review, run `forget`. `read` still shows that ticket's tab.
- `grep -nw rex SKILL.md swarm.sh` finds no `rex` command, only the driver's path.
- The real check is 03.
