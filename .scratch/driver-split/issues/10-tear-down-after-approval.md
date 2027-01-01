# Tear down a ticket once it is approved and merged

Status: ready-for-agent

Blocked by: nothing

Phase: none. It can be merged into `main` on its own, before 05.

Today the user has to run `/swarm-tickets teardown` after the agents have merged their tickets. Instead, "approved"
should be enough: the agent merges its ticket, and the main window, which launched the swarm, then tears down that ticket.

## Wanted

Mostly text in `SKILL.md`. An agent never tears down its own ticket.

- **Launch:** after opening the tabs, the main window starts one background wait per ticket. Each ends when that ticket's
  done mark, `refs/swarm/done/ID`, exists. The user can keep using the main window meanwhile.
- **When a wait ends:** the main window reads the ticket's tab until the agent is idle, shows the user the agent's last
  message, and tears down that ticket only. This works the same whether the user approved in the ticket's tab or in the
  main window.
- **Same checks as now:** the conditions and order in "Teardown" apply. If one doesn't hold, for example uncommitted files,
  a question from the agent, or a program the user may have started, leave the ticket as it is and tell the user why.
- **Done marks stay** until every ticket in the swarm is torn down, because waiting tickets need them. Then do the last
  steps of "Teardown": `forget`, and fast-forward the main folder.
- **`/swarm-tickets teardown` stays** as it is, for swarms whose main window was closed or restarted. That ends its waits.
- **Tell the user:** the launch report says that approving a ticket also closes its tab and removes its worktree and
  branch, so questions for its agent come first. The closing line in `agent.md` says it too.

## Notes

- The wait can be a loop in a background shell command:
  `until git rev-parse -q --verify refs/swarm/done/12 >/dev/null; do sleep 15; done`. Claude Code wakes the session when
  it ends. Add a `swarm.sh` command only if the loop isn't enough.
- The agent sets the done mark before it writes its last message, so the mark alone doesn't mean that it is idle.
- `open` deletes an old done mark for the ticket, so start the wait after `open`.
- A ticket that is approved but held back from merging has no done mark, so it stays open.

## Out of scope

- Waits that survive closing the main window.
- Agents that close their own tab.

## How to check it

In a throwaway repo with two tickets, 02 blocked by 01:

- Approve 01 in its own tab. Without another message from the user, the main window shows its last message and removes its
  tab, worktree and branch. 02 still starts, and 01's done mark is still there.
- Leave an uncommitted file in 02's worktree after its agent has merged and before the wait ends, then let it end. The
  main window leaves 02 alone and names the file.
- Remove the file and run teardown. No tabs, worktrees, branches or done marks are left.
- Repeat with the approval typed in the main window.
