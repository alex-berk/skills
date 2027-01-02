# Ignore unsent text in an agent's input line

Status: ready-for-agent

Blocked by: nothing

Claude Code shows a dimmed suggestion in an empty input line. `swarm.sh read` prints plain text, so the suggestion looks
like something the user typed. In real swarms it said "keep both differences, approved" and "03 passed, merge it", which
the user had not written. Today the main window stops and asks the user about such text, or could take it for an approval.

## Wanted

Only text changes, so that it works with every driver.

- **`SKILL.md`, "Review from here":** the main window ignores whatever is in an agent's input line. It isn't a message, an
  approval or a reason to ask. Only messages that were sent count.
- This replaces the condition that the input line is empty, and the question to the user about a draft.
- **After `send`,** the main window reads the tab and checks that its line arrived on its own. If a real draft was in front
  of it, both were sent as one message: tell the user what was sent, and check what the agent made of it.
- **`spec.md`:** the sentence about checking for a draft before `send` changes to match.

## Notes

- Typing replaces a suggestion, so only a real draft can end up in front of the line.
- `send` doesn't clear the input line first, because that would delete the user's draft.

## Out of scope

- Telling suggestions and drafts apart. That needs styling, which not every driver can read.

## How to check it

In real Rex, with an agent that is ready for review:

- Its input line shows a suggestion such as "approved". The main window doesn't treat it as an approval or ask about it.
- Approve in the main window while the suggestion is there. The agent gets only the approval line.
- Type a draft in the tab without sending it, then ask for a change in the main window. The main window reports that the
  draft was sent along.
