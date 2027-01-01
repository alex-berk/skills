# Tell the main window when an agent asks something

Status: ready-for-agent

Blocked by: nothing

Phase: none. 13 also edits `swarm.sh`, and 11 and 13 also edit `agent.md`, so build them one after the other, or expect
small conflicts.

The main window's wait for a ticket ends only when its done mark exists. In a real swarm, an approved agent couldn't merge
and asked the user how to. The main window had reported that the merge was under way, and never noticed the question. The
user has to find it in the agent's tab.

## Wanted

- **New command `swarm.sh ask ID`:** sets a question mark for the ticket, the git ref `refs/swarm/question/ID`. An agent
  runs it whenever it stops to ask the user something before or after approval. `agent.md` says so. The normal hand-over
  for review isn't a question.
- **New command `swarm.sh wait ID`:** ends when the ticket has a done mark or a question mark, and prints `done` or
  `question`. It checks every 15 seconds. `SKILL.md` runs it in the background instead of its own `until` loop.
- **On a question mark,** the main window reads the tab, shows the user the question and the ticket ID, deletes the mark
  and starts a new wait. It passes the answer on with `swarm.sh send`, or the user answers in the agent's tab. It never
  answers by itself.
- **If both marks exist,** the ticket is done, and the main window carries on with "After a ticket is done".
- `done`, and `open` for the same ticket, delete a leftover question mark. So does `forget`, for all tickets.

## Notes

- Deleting the mark before starting the new wait matters: otherwise that wait ends at once.
- A question mark must not start the tickets that wait for this one. Only a done mark does.

## Out of scope

- Telling the main window that a ticket is ready for review.
- Noticing that an agent is stuck without saying so.

## How to check it

With the fake driver:

- `ask 12` sets the mark, and a ticket waiting for 12 doesn't start.
- `done 12`, opening 12 again, and `forget` each delete it.
- `wait 12` ends with `question` after `ask 12`, with `done` after `done 12`, and with `done` if both marks exist.
- `ask` for a ticket without a record fails with a clear message.

In real Rex, in a throwaway GitHub repo that allows no merge method the agent was told to use:

- Approve a ticket in its tab. The main window shows the agent's question without a message from the user.
- Answer in the main window. The agent gets the answer, and the ticket is merged and torn down.
