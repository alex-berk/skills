# Close an agent's session only when its work is finished

Status: ready-for-agent

Blocked by: 12, for the question mark

Teardown checks that a ticket is merged, its worktree is clean and its agent is idle. That misses a user who asked for
something after approving, and `swarm.sh close` closes the tab whatever the state is. Closing the tab also doesn't always
end the session: in a real swarm an agent had moved to a Claude Code background session and kept running.

## Wanted

**The latest messages decide, in `SKILL.md`.** Before closing a tab, in "After a ticket is done" and in "Teardown", the
main window looks at the last messages that were sent in the agent's session. It is finished only if:

- the last message from the user is the approval, typed in the tab or passed on by the main window, and
- the agent has answered it, is idle, and asks nothing in its last message.

Otherwise the tab stays open, and the main window tells the user why:

- The user wrote something after the approval, even if the agent has answered it: ask whether the ticket can be closed.
- The agent's last message asks for "approved": it waits for the user, so it isn't finished.
- The agent names a follow-up of its own ticket that is still open, such as a check that hasn't passed: show it and ask.

Unsent text in the input line is still ignored. Messages that Claude Code adds itself, such as task notifications, aren't
from the user.

**`swarm.sh close ID` refuses** while the ticket has a worktree and one of these holds. It names the reason:

- the worktree has uncommitted files,
- the ticket has no done mark, or has commits that were made after the merge,
- the ticket has a question mark.

A ticket that is only waiting for a blocker has no worktree, so it can still be closed. `close --force ID` skips the checks,
for when the user says that a ticket is to be given up.

**Background sessions, in `SKILL.md`:** if the agent's session is still running after its tab is closed, stop it with
`claude stop ID`. The same conditions apply first.

## Notes

- If the approval has scrolled out of what `read` prints, look it up in the agent's session log in `~/.claude/projects`.
- `claude agents --json` lists background sessions with their folder, status and ID. `claude stop` keeps the conversation.
- Look at the messages right before closing, because the user can write in the tab at any time.
- After 13, a done mark can point to a squash commit. "Commits after the merge" has to work with that too.

## How to check it

With the fake driver: `close` refuses for each of the three reasons and names it. It works for a merged ticket, for a waiting
one, and with `--force`.

In real Rex, with one ticket each:

- Approve, and write nothing else. The ticket is torn down.
- Approve, then send a question in the tab. The tab stays open, and the main window asks.
- Approve, then type something without sending it. The ticket is torn down.
- Move the agent to the background and approve. Nothing of it is left running after the teardown.
