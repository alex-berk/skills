# Add a driver for iTerm2

Status: ready-for-agent

Blocked by: nothing

The spec left new drivers out of the first split. With this one, a swarm can run in iTerm2 without Rex.

## Wanted

- **`drivers/iterm2.sh`** with `open`, `list`, `read`, `send` and `close`, as in the driver contract in `../spec.md`. The
  core, `SKILL.md`'s rules and `agent.md` don't change for it.
- **`open`** doesn't move the focus. The tab shows the full title and stays open after its command ends.
- **`read`** also prints text that has scrolled off the screen, as the Rex driver does.
- **Choosing the driver:** without `SWARM_DRIVER`, `swarm.sh` uses the Rex driver if it runs in Rex, and this one if it runs in
  iTerm2. Anywhere else it uses Rex, as today. `swarm.sh list` names the driver it used.
- `README.md` and the description in `SKILL.md` no longer say that Rex is always needed.

## Notes

- iTerm2 has two ways in. Its docs call AppleScript deprecated, describe only the visible text, and don't say whether a tab
  can open in the background. The Python API has `async_create_tab(select=False)`, `async_send_text`, `session_id`,
  `async_close(force=True)` and the scrollback. So try the Python API first.
- The Python API needs a Python module, and the user probably has to allow it in iTerm2's settings. Check what is needed,
  and let the driver fail with a message that says it. Don't change the user's iTerm2 settings or install anything without
  asking.
- Also read iTerm2's page "Claude Code Integration". It wasn't read for this ticket.
- Rex sets `REX_BLOCK`. Check what iTerm2 sets, and that a Rex tab can't be mistaken for it.
- A tab whose session was closed by hand must not be in `list`.
- Installed on the user's Mac: iTerm2 3.7.11.

## How to check it

- With a fake in place of iTerm2: the five commands, a partial or unknown ID, and iTerm2 not running or not allowing access.
- The choice of driver in Rex, in iTerm2 and elsewhere, and with `SWARM_DRIVER` set.
- In real iTerm2: the swarm from ticket 03's steps, with approval, one change request and teardown. The focus doesn't move.
- In real Rex, `open`, `read`, `send` and `close` work as before.
