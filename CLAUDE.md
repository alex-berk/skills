# Skills

- The main folder's `main` is the live skill: `~/.claude/skills/swarm-tickets` resolves to it. Updating `main` there
  deploys.
- Tickets are in `.scratch/<feature>/issues/NN-*.md`, with numbers that are unique across features. `Status:` is
  `ready-for-agent`, `ready-for-human` or `resolved`. `Blocked by:` names other tickets.
- Check: `skills/swarm-tickets/tests/test.sh`. It uses a fake driver, so a change to how tabs are used also needs a run in
  real Rex.
- Terms: `GLOSSARY.md`.
