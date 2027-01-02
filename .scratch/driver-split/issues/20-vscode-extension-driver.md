# Add a driver for the Claude extension in VS Code

Status: ready-for-agent

Blocked by: 19, for choosing the driver

The user wants to run a swarm with Builders in the chat panel of Claude's VS Code extension. Its docs don't describe enough
for the driver contract, so find out first whether it can work.

## What the docs say

| The driver needs | The extension |
| --- | --- |
| `open` | `vscode://anthropic.claude-code/open?prompt=...` opens a tab in the focused window. The prompt is filled in, but **not sent** |
| Run a command in the tab | Not possible in the chat panel. 07 split `start` into `prepare` and `launch` for this |
| `list`, `send`, `close` | Not described |
| `read` | Not described. The extension shares its conversation history with the CLI |

## Step 1: find out

Try it in a throwaway repo, and write the result into this ticket:

- Can a Builder start in its own worktree, with its prompt sent, without the user pressing a key?
- Can the Lead read a Builder's messages, for example from its session log, and tell whether it is idle?
- Can the Lead send it a message and close it?
- Could Claude Code's background sessions do this instead (`claude agents --json`, `claude logs`, `claude stop`), with the user
  opening one in VS Code through the `session` parameter?

Use only documented ways in. Don't control VS Code by simulated clicks or keys, and don't change the extension's files.

**Then stop and ask the user,** whatever the result is. Show what works, what doesn't, and the options: a driver for the whole
contract, one where the user presses Return or closes tabs by hand, Claude Code in VS Code's terminal instead of the panel, or
no driver.

## Step 2: build what the user chose

- `drivers/vscode.sh`, chosen automatically when the Lead runs in VS Code.
- What the driver can't do fails with a clear message. It never pretends to have sent or closed something.
- If the contract has to change, for example because a tab can't run a command, change it in `../spec.md` first. The other
  drivers keep working.

## How to check it

- Step 1: each answer names the command or page it is based on, and what was seen.
- Step 2, with a fake in place of VS Code: the five commands, and each thing that isn't supported.
- Step 2, in real VS Code: the swarm from ticket 03's steps, with approval, one change request and teardown.
