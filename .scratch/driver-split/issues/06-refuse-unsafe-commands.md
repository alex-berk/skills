# Refuse commands that would lose track of a ticket

Status: ready-for-agent

Blocked by: 05

Phase: 2, new logic

## Wanted

- **`open`** refuses while the ticket's recorded tab or worktree exists. Otherwise it replaces the old record.
- **A failed `open`** deletes the ticket's prompt file and record.
- **The waiting tab** stops with an error if either file is gone. It checks after the wait for blockers and before
  it creates the worktree.
- **`forget`** refuses while any recorded tab or worktree exists, and names those tickets. It also refuses if the driver
  can't list the tabs. When it does run, it deletes the records too, which 02 left in place.
- **`send`** refuses text with a line break. `SKILL.md` says to put the user's words on one line.
- **Teardown step 4** in `SKILL.md` runs `forget` once no ticket in the swarm has a tab or worktree left.

## How to check it

With the fake driver:

- Open 12 twice while it waits for a blocker. The second `open` refuses, and the first tab's files are unchanged.
- Close 12's tab and open it again. It works.
- Let the driver open the tab but report a failure. Both files are gone, and that tab stops with an error: no worktree,
  no branch, no `claude`.
- Run `forget` with a ticket in review, and with a driver whose `list` fails. Both refuse, and the done marks and
  records are still there.
- Send text with a line break. Nothing reaches the tab.
