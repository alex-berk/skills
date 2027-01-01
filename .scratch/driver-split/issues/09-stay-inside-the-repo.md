# Keep the swarm inside the current repo

Status: ready-for-agent

Blocked by: nothing

Phase: none. It isn't part of the split, and can be merged into `main` on its own.

A survey in this repo also inspected worktrees, branches and pull requests in `scale-dashboard`, and ran `git fetch`
there, because ticket 04 mentions old swarms in other projects. Nothing in the skill says to stay in the current repo.
Nothing says where worktrees belong either, although `swarm.sh` already puts them inside the repo.

## Wanted

Only the rules in `SKILL.md` and `agent.md` change, not `swarm.sh`.

- **Scope, in `SKILL.md`:** survey, launch, review and teardown look only at the current repo: its files, worktrees,
  branches, pull requests and swarm tabs. They don't read, fetch or change another project unless the user asks for
  that in their own message. A ticket that mentions other projects isn't such a request.
- **Survey, in `SKILL.md`:** it reads tickets but doesn't carry out their steps. If a ticket needs work in another
  project, the survey says so under "Needs your decision" and doesn't look there.
- **Worktrees, in `SKILL.md` and `agent.md`:** a swarm's worktrees are always in `<repo>/.claude/worktrees/`, inside the
  main folder of the repo being built. Never in `~/.claude` or anywhere else outside that repo. Agents use the
  worktree they were given and create no others.

## Out of scope

- Moving the worktrees to another folder in the repo, or changing their names. 05 changes the names.
- Checks in `swarm.sh` that enforce these rules.

## How to check it

Start Claude with `claude --plugin-dir <worktree of the branch>`, so the live skill isn't used.

- While 04 is unfinished, run `/alex-berk:swarm-tickets` in this repo. The survey lists 04 as needing the user and says that
  it involves other projects. No command in the session reads or fetches another project.
- Then ask it to check `scale-dashboard` for old swarms. It does, because the user asked.
- Launch one small ticket in a throwaway repo. `git worktree list` there shows its worktree under
  `<repo>/.claude/worktrees/`, and `~/.claude/worktrees` has nothing new.

These are instructions to an agent, not enforced by code, so one passing run doesn't prove that it always follows them.
