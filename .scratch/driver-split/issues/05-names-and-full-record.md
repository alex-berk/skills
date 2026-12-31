# Name tabs and worktrees by ticket ID and title

Status: ready-for-agent

Blocked by: 03

Phase: 2, new logic

## Wanted

- For ticket 12, "Dismiss failed", the tab is `12 Dismiss failed` and the worktree `.claude/worktrees/12-dismiss-failed`.
  The rules are under "Naming" in `../spec.md`.
- The record also holds the worktree path. It is written before the tab opens, and the tab ID is added afterwards.
- `done` and `list` find worktrees by the record, not by a `swarm-` prefix. This includes programs and containers.
- `open` refuses if the folder exists or another ticket's record has it.

## Notes

- Transliterate with `osascript -l JavaScript` and `stringByApplyingTransformReverse("Any-Latin; Latin-ASCII; Lower", false)`.
  It took about 0.15 seconds. macOS `iconv` stops with an error on Cyrillic.
- Pass the title as an argument, never inside the script text, so quotes in a title can't break it.
- Match whole folder names: `12-dismiss` must not match `12-dismiss-failed`.

## How to check it

| ID and title | Folder |
| --- | --- |
| 12, Dismiss failed | `12-dismiss-failed` |
| 12, Fix café login | `12-fix-cafe-login` |
| 12, Отклонить загрузку | `12-otklonit-zagruzku` |
| 12, !!! | `12` |
| 12, Fix café login, without `osascript` | the "é" is dropped, and `open` still works |

- The tab shows the full title in every case.
- A program running in one of Claude Code's own worktrees isn't listed.
- Swarms in two repos: each `list` shows only its own tabs.
