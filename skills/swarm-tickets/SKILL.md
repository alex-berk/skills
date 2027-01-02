---
name: swarm-tickets
description: Run several tickets in parallel, one agent per Rex tab and git worktree, then tear it all down.
argument-hint: "[ticket ids | teardown]"
disable-model-invocation: true
---

# Swarm tickets

A **swarm** is a set of tickets built at the same time. Each has its own Builder, Rex tab, git worktree and branch. A ticket is **done** only when the user has approved it and it is merged. That is also what starts the tickets blocked by it.

You are the **Lead**: you run the swarm, pass on the user's approvals and tear down. Each ticket has a **Builder**, the session that writes its code. What Builders follow is in [agent.md](agent.md).

Choose by the arguments:

- none: **Survey**
- ticket ids: **Launch**
- `teardown`: **Teardown**

## Stay in this repo

Survey, launch, review and teardown look only at the current repo: its files, worktrees, branches, pull requests and swarm tabs. Read, fetch or change another project only when the user asks for that in their own message. A ticket that mentions another project isn't such a request.

A swarm's worktrees are always in `<repo>/.claude/worktrees/`, inside the main folder of the repo being built, never in `~/.claude` or anywhere else outside it. `swarm.sh open` puts them there, so create none yourself.

## Ticket format

Every branch needs to know where the tickets are, what blocks each one, which are ready for an agent, and how a finished one is marked. Use the project's agent instructions (`CLAUDE.md`, `AGENTS.md` and what they point to), then the tickets themselves. If any of the four is still unclear, ask the user, and offer to save the answer in the project's `CLAUDE.md`.

Status fields go stale. Before you rely on one, compare it with the ticket's checkboxes, the merged pull requests and the code.

## Survey

Read every unfinished ticket, without carrying out its steps, and show three lists, changing nothing:

1. **Can start now**: ready for an agent, and every blocker is done.
2. **Waiting**: ready, with the unfinished tickets that block it.
3. **Needs your decision**: with the open questions, in plain words. Mark the ones the user put off. A ticket that needs work in another project goes here: name the project, and don't look there.

Recommend which tickets to swarm. Done when every unfinished ticket is in a list or named as left out, with the reason.

## Launch

1. Read each chosen ticket and its blockers in full. Settle these with the user before opening anything:
   - A blocker that is neither done nor in the swarm: add it, or leave the ticket out.
   - An open question in a ticket.
   - Tickets or docs that the Builders need but that aren't on the base branch yet. Builders branch from `origin`'s default branch, or from the local one when there is no remote, so they don't see uncommitted or unpushed files. Add or update tickets and docs from the main folder, on a short branch without a worktree. Switch back to the base branch as soon as it's pushed and merged.
2. Show the plan: what starts now, what waits for what, the branch names, and which tickets probably change the same files. Suggest running those one after the other. Get the user's OK.
3. Open the tabs, blockers first. Run this once per ticket, with the ticket's own prompt on stdin:

   ```sh
   <this skill's folder>/swarm.sh open --id 12 --title "Dismiss failed" --branch feat/dismiss-failed --after 07 <<'PROMPT'
   Ticket: .scratch/mvp/issues/12-dismiss-a-failed-download.md
   Checks: uv run pytest; uv run mypy
   Marking it finished: tick the checkboxes you verified.
   Notes: ticket 42 is built at the same time and changes the same screens.
   PROMPT
   ```

   `--after` takes the ids of blockers in this swarm, separated by commas. Leave it out if there are none. The prompt names the ticket, the project's checks, how a finished ticket is marked, and anything this Builder must know about the others. The script adds the rest.

   The tab is named `12 Dismiss failed` and the worktree `.claude/worktrees/12-dismiss-failed`. If `open` stops and asks for `--latin-title`, run it again with the same options and prompt, plus `--latin-title` and the title written in English letters by you: transliterate it, don't translate it. Only the folder name uses it.

   `open` refuses a ticket that still has a tab or worktree. To retry one that is only waiting, run `swarm.sh close 12` first. If `open` fails because the tab couldn't be opened, run it again: a tab that appeared anyway stops by itself, and the user can close it.
4. Start one wait per ticket, each as its own background command in this repo. Do this after `open`, which deletes an old done mark:

   ```sh
   until git rev-parse -q --verify refs/swarm/done/12 >/dev/null; do sleep 15; done
   ```

   You are woken when it ends, so leave it running and stay available to the user. Then follow **After a ticket is done**.
5. Read each tab with `swarm.sh read 12`. Done when every ticket has a wait, every unblocked tab shows a working Builder and every other tab says what it is waiting for. Report the tabs, and tell the user:
   - They can approve each ticket in its own tab or here.
   - Approving a ticket also closes its tab and removes its worktree and branch, so questions for its Builder come first.
   - This works while this window stays open. After closing or restarting it, they run `/swarm-tickets teardown`.

## Review from here

The user can approve a ticket or ask for changes in this window, and you pass it on. Approve only when the user's own message here clearly approves that ticket. "Approved" without an id is clear only if exactly one ticket is ready for review; otherwise ask which. Finished work, passing checks or your own opinion are never approval.

1. Read the ticket's tab with `swarm.sh read 12`. The Builder must have said it is ready for review and be idle. If the user hasn't seen its summary, show it with the approval question. Only messages that were sent count. Ignore whatever is in the input line, even "approved": Claude Code puts its own suggestions there, and they look like typed text. It isn't a message, an approval or a reason to ask the user.
2. Type one line into the tab. This also presses Return:

   ```sh
   <this skill's folder>/swarm.sh send 12 'Approved by the user in the Lead: ticket 12'
   ```

   For changes, send `From the user in the Lead: ` and their words instead, all on one line: `send` refuses line breaks.
3. Read the tab again, and check that your line arrived as a message on its own. If the user had a draft in the input line, both were sent as one message: tell the user exactly what was sent, and check what the Builder made of it. Done when the Builder has started on your line. Report the merge once the Builder confirms it, not before.

## After a ticket is done

A wait that ends means that this ticket is approved and merged, wherever the user approved it. Tear down that ticket only, without asking for another approval:

1. Read its tab with `swarm.sh read 12` until the Builder is idle. It sets the done mark before it writes its last message, so the mark alone doesn't mean that it is finished.
2. Show the user the Builder's last message. Closing the tab ends the session, so this is their last view of it.
3. Follow steps 1 and 2 of **Teardown** for this ticket. If a condition doesn't hold, leave the ticket as it is, and tell the user exactly why, such as the names of the uncommitted files, and that `/swarm-tickets teardown` removes it once that is settled.
4. Report what was stopped and removed. Keep the done marks, because waiting tickets need them. Once no ticket in the swarm has a tab or worktree left, finish with steps 4 and 5 of **Teardown**.

## Teardown

1. Run `swarm.sh list`, then check every ticket: its tab, its Builder's session, its pull request and checks, and whether its branch is merged into the freshly fetched base. Pull requests also show tickets whose tab is already closed. The list also shows programs and containers left running from a worktree, such as dev servers and test browsers. It finds them by folder, so also read the Builder's tab for anything it started elsewhere.
2. Tear down a ticket only if all of these hold: its branch is merged, its worktree has no uncommitted files, its ignored files are only caches and dependencies, and its Builder is idle with nothing left to ask. For those, in this order:
   1. Stop what the Builder started: containers with `docker compose down` in the worktree, or `docker rm -f` for one started with `docker run`. Then servers and other programs, by process id. Keep Docker volumes and report them. If the user may have started something, such as an editor or their own shell, ask first.
   2. Close the tab with `swarm.sh close 12`, which ends the Builder's session.
   3. Run `swarm.sh list` again. Go on only when nothing is left running for this ticket. A server can outlive its tab.
   4. Remove the worktree, and delete the branch locally with `git branch -d` and on the remote.
3. Leave every other ticket as it is, and say what it is waiting for.
4. Once no ticket in the swarm has a tab or worktree left, run `swarm.sh forget`, which deletes the swarm's done marks, prompts and records. If it refuses, it names the tickets that aren't torn down: leave those as in step 3. If the main folder is clean and on the base branch, fast-forward it.
5. Report per ticket: merged or not, checks, what was stopped and removed, the Builder's questions, what wasn't tested, and whether it is deployed. Teardown never deploys.
