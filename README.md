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
| `/alex-berk:grill` | Interviews you about a plan, showing the upside and downside of every answer, and writes the glossary and ADRs along the way. | The `mattpocock-skills` plugin. |

## Add a skill

Put it in `skills/<name>/SKILL.md`. To try it before pushing, run `claude --plugin-dir .` in this folder.

## Credits

`grill` is adapted from `grilling` in [Matt Pocock's skills](https://github.com/mattpocock/skills), under the [MIT license](skills/grill/LICENSE).
