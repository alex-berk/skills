# Swarm-tickets split design

Dec 30, 2026 · @Alex · updated Dec 31, 2026

The swarm-tickets skill will be split into a core that knows about tickets and git, and a driver that knows about Rex. Adding another environment later should mean writing one driver file, without touching the workflow or approval rules.

## Scope

**In scope**

- Move every Rex command into one driver.
- Save each ticket’s tab ID and worktree path when it is opened.
- Name tabs and worktrees by ticket ID and title.

**Out of scope**

- New drivers for iTerm, tmux or the Claude Code chat panel in VS Code.
- Detecting the environment, or fallbacks for jobs a driver can’t do.
- Agents other than `claude`.

The survey, launch, approval and teardown rules stay as they are, with one exception: teardown runs `forget` once no ticket in the swarm has a tab or worktree left. Today it runs once no tab is left waiting, which can be true while tickets are in review.

## Layout

```
swarm-tickets/
  SKILL.md         workflow, no rex commands
  agent.md         unchanged
  swarm.sh         tickets, blockers, worktrees, done marks
  drivers/rex.sh   open, list, read, send, close
```

`SKILL.md` calls only `swarm.sh`, with ticket IDs. `swarm.sh` looks up the saved tab ID and passes it to the driver.

The core tests and their fake driver also stay in the repo.

## Driver contract

| Command | What it does |
| --- | --- |
| `open TITLE DIR -- COMMAND...` | Opens a tab in the background, runs the command in it, prints the tab ID |
| `list` | Prints the ID of every open tab, one per line. Fails if it can’t check |
| `read ID` | Prints the tab’s recent text |
| `send ID TEXT` | Types the text and presses Return |
| `close ID` | Closes the tab, which ends the agent’s session |

A driver knows nothing about tickets, blockers or git. `SKILL.md` ignores whatever is in the input line before `send`, and checks afterwards that the line arrived on its own, because a draft in front of it is sent along.

`swarm.sh send` refuses text with line breaks, because a break could submit the first part early. `SKILL.md` puts the user’s words on one line.

## Naming

For ticket 12, “Dismiss failed”:

- Tab: `12 Dismiss failed`
- Worktree: `.claude/worktrees/12-dismiss-failed`

The worktree name is the ticket ID plus the title, in this order:

1. Non-English letters are transliterated with a tool built into macOS: “Fix café login” gives `fix-cafe-login`, and “Отклонить загрузку” gives `otklonit-zagruzku`. Where that tool is missing, the model running the swarm writes the title in English letters: `open` stops and asks for it, and the model runs it again with `--latin-title`. Letters are never dropped silently.
2. The title is put in lowercase, and anything other than a–z and 0–9 is turned into hyphens.
3. If nothing usable is left of the title, the name is just the ticket ID.

The tab keeps the full title. `open` refuses if the folder already exists or another ticket has it.

## Swarm bookkeeping

The core keeps two small files per ticket in `.git/swarm/`. They are not the ticket itself: ticket files, branches and code are never touched by this. For ticket 12:

- **Prompt file, `12.md`:** the instructions the agent starts with. It already exists today.
- **Record (new):** the worktree path, such as `.claude/worktrees/12-dismiss-failed`, the branch, the base, the blockers and the tab ID.

How they are used and deleted:

- `list`, `read`, `send`, `close` and `done` use the record instead of matching on names. Swarms in two repos no longer get mixed together.
- `list` looks for leftover servers and containers only in recorded worktrees. Claude Code’s own worktrees share the folder and are left alone. It matches the whole folder name, so `12-dismiss` doesn’t also match `12-dismiss-failed`.
- The record is written before the tab opens, and the tab ID is added afterwards.
- If a tab fails to open, both files for that ticket are deleted. No worktree exists yet, so no work is lost.
- The tab may have opened anyway, for example if Rex timed out before replying. So after waiting for blockers and before creating the worktree, the ticket stops with an error if either file is gone.

## Changes to existing commands

- **`open`** refuses while the ticket’s recorded tab or worktree still exists. Otherwise it replaces the old record. To retry a waiting ticket, close its tab first.
- **`forget`** refuses while any recorded worktree or tab still exists, and names those tickets. It also refuses if the driver can’t list the tabs. Today it can run while tickets are in review, which would now lose track of their tabs and worktrees.
- **`start ID`** runs two new commands one after the other in the Rex tab: `prepare ID` waits for blockers and creates the worktree, and `launch ID` runs `claude` in it. Nothing changes for Rex users. We split them now anyway, because the chat panel can’t run a script inside its tab, so its future driver needs them apart.

## Order of work

The work has two phases, so that a problem in the split can’t hide behind a change in the rules.

1. **Split.** Rex commands move into the driver, and `SKILL.md` calls `swarm.sh read`, `send` and `close`. The record holds only the tab ID. Names, worktree folders, `open`, `done` and `start` behave as before, and so does `forget`, except that it leaves the records alone. The one visible fix is that `list` works with several Rex sessions open.
2. **New logic.** Naming by title, the full record, the new refusals, and `prepare` and `launch`.

The order is 01, merge, 02 and 04, 03, merge, 05, 06, 07, 08, merge. The `list` fix (01) is merged on its own, because tearing down the old swarms (04) needs it in the live skill. Phase 2 starts only after a real Rex swarm has passed on phase 1 (03).

## Checks

1. The core tests run in a throwaway repo with the fake driver. After phase 1 they cover today’s behaviour: blockers, `done`, `list`, `read`, `send`, `close` and `forget`. Phase 2 adds:
   - naming
   - `prepare` and `launch` run separately
   - opening the same ticket twice
   - a tab that opens although `open` failed
   - `forget` refusing, both for a leftover ticket and when the tabs can’t be listed
   - line breaks in `send`
2. At the end of each phase, run a real Rex swarm of two dummy tickets, one blocked by the other, through approval and teardown. The fake driver can’t cover this. Start it from the branch’s worktree with `claude --plugin-dir`, so the live skill isn’t touched.
3. Tear down every old swarm, in every project, before phase 1 reaches the `main` checkout, and check again before phase 2 does. The live skill is a link to that folder, so the new version is live as soon as it is merged there. Phase 1 can’t find tabs that were opened before it, and phase 2 won’t recognise the old `swarm-` names either.

The fake driver needs a way in, so `swarm.sh` reads an optional `SWARM_DRIVER` setting with the path to a driver script, and uses its own `drivers/rex.sh` when it isn’t set.

## Rex tab IDs

Rex calls a tab a window, and the terminal inside it a block. Each has its own ID, and the driver needs both:

- `read` and `send` use the block ID (`rex capture`, `rex send`).
- `close` uses the window ID ([`rex window close`](https://www.superlogical.com/rex/docs/reference/cli)).

`rex window new --json` returns both. The driver joins them into one tab ID, and its `list` prints the same joined ID. The core saves it without knowing what is inside.

Tabs open in the current Rex session. `list` looks in every session, one at a time, because `rex window ls -A` can’t print JSON. If a swarm is launched from outside Rex while several sessions are open, `open` fails and shows Rex’s error.
