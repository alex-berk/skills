# Skills

A Claude Code plugin.

## Install

```sh
claude plugin marketplace add alex-berk/skills
claude plugin install alex-berk@alex-berk
```

Restart Claude Code afterwards. To update:

```sh
claude plugin marketplace update alex-berk
claude plugin update alex-berk@alex-berk
```

## Skills

| Command | What it does | Needs |
|---|---|---|
| `/alex-berk:swarm-tickets` | Builds several tickets in parallel, one agent per Rex tab and git worktree, then tears it all down. | Rex and its `rex` command, `git`, `jq`. `gh` for pull requests. Used only on macOS so far. |

## Add a skill

Put it in `skills/<name>/SKILL.md`. To try it before pushing, run `claude --plugin-dir .` in this folder.

