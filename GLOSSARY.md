# Swarm tickets

Building several tickets at the same time, each with its own agent, under the user's approval.

## Language

**Swarm**:
A set of tickets built at the same time.

**Ticket ID**:
What identifies a ticket in its project, such as `12` or `AB-12`.
_Avoid_: Ticket number

**Done**:
The state of a ticket that the user has approved and that is merged.
_Avoid_: Finished, ready for review

**Tab**:
The place where one ticket's agent runs and the user can talk to it.
_Avoid_: Window, block, pane (except when describing Rex itself)

**Core**:
The part that knows about tickets and git, and nothing about where tabs live.

**Driver**:
The part that controls tabs in one environment, such as Rex, and knows nothing about tickets or git.
_Avoid_: Adapter, backend, plugin

**Record**:
What the core remembers about an opened ticket: its tab and its worktree.
_Avoid_: State file, metadata
