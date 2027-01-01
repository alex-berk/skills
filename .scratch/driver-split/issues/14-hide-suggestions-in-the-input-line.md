# Leave Claude Code's suggestions out of what `read` prints

Status: ready-for-agent

Blocked by: nothing

Claude Code shows a dimmed suggestion in an empty input line. `swarm.sh read` prints plain text, so the suggestion looks
like something the user typed. In real swarms it said "keep both differences, approved" and "03 passed, merge it", which
the user had not written. The main window then reports a draft that isn't there, or could take it for an approval.

## Wanted

- `read` in `drivers/rex.sh` leaves out dimmed text in the input line, so an input line with only a suggestion is empty.
- Text that the user typed there still shows, and so does dimmed text anywhere else.
- `SKILL.md`, "Review from here": text in an input line is never an approval. Only a message that was sent counts.

## Notes

- `rex capture --format=vt` keeps the styling. In a real capture, the suggestion was between `ESC[2m` and `ESC[0m`, on the
  line that starts with `❯`:
  `❯ ESC[0mESC[2m03 passed, merge itESC[0m`
- Messages that were sent also start with `❯`, but aren't dimmed.
- A long suggestion can wrap onto the next line.
- The output must otherwise stay the plain text it is today.

## How to check it

- With a fake `rex` that prints saved captures: a suggestion, typed text, a sent message, a wrapped suggestion, and dimmed
  text elsewhere.
- In real Rex: `read` a tab that shows a suggestion, then type something there without sending it and `read` again.
