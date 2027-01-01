# Hold an approved ticket back from merging

Status: ready-for-agent

Blocked by: nothing

"Approved" always means "merge". Some tickets can be approved but may only be merged later, for example after a manual
check of the whole branch. That happened twice, and each time the exception was written by hand into the prompt. The second
time, three tickets also went to one agent, because a ticket can't start until its blocker is merged. The user noticed only
afterwards.

## Wanted

- **`swarm.sh open --hold REASON`** adds a line `Hold: REASON` to the agent's prompt, such as
  `Hold: until ticket 08 has passed`.
- **`agent.md`:** with a `Hold:` line, "approved" means that the work is committed and pushed, not merged. The agent
  doesn't run `done`, says what it is waiting for, and merges once the user says that the hold is over. The closing line of
  the hand-over says so.
- **`SKILL.md`, launch:** the plan names each ticket that is held and why. If another chosen ticket is blocked by a held one,
  it can't start, so ask the user before launching: leave it for later, merge without the hold, or give the tickets to one
  agent on one branch. Never choose that without asking.

## Notes

- A held ticket has no done mark, so the tickets waiting for it don't start and it isn't torn down.
- The line from the main window that ends a hold is the user's own decision, like an approval.

## How to check it

With the fake driver:

- `open --hold "until 08 has passed"` puts that line in the prompt. Without `--hold` there is none.

In real Rex:

- Approve a held ticket. Its branch is pushed, nothing is merged, and its tab stays open.
- Say that the hold is over. It is merged and torn down.
- Ask for a swarm in which a ticket is blocked by a held one. The main window asks before it opens any tab.
