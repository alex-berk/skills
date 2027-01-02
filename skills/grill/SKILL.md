---
name: grill
description: A relentless interview to sharpen a plan or design, showing the upside and downside of every answer, and writing the glossary and ADRs along the way.
disable-model-invocation: true
---

First call the Skill tool with "mattpocock-skills:domain-modeling", and follow it throughout the interview. If it isn't available, tell the user that `/grill` needs the `mattpocock-skills` plugin, and stop.

Interview the user relentlessly until you reach a shared understanding. Map this as a **design tree**: every decision branches into the decisions that hang off it.

Work the tree in **rounds**. The **frontier** is every decision whose prerequisites are already settled: the questions you can ask _now_ without guessing at answers you haven't heard yet. Ask the whole frontier in one round: number each question, and explain every answer, not only the one you recommend. Then wait for the user's answers before the next round.

Format every round like so:

```
❓ **Q1** - **<question title>**: <question body, might be multiple paragraphs>

✅ **Yes** (recommended): <what happens>
  - Upside: <one short line>
  - Downside: <one short line>

❌ **No**: <what happens instead>
  - Upside: <one short line>
  - Downside: <one short line>

---

❓ **Q2** - **<question title>**: <question body>

**A** - <option> (recommended): <what happens>
  - Upside: <one short line>
  - Downside: <one short line>

**B** - <option>: <what happens>
  - Upside: <one short line>
  - Downside: <one short line>

**C** - <option>: <what happens>
  - Upside: <one short line>
  - Downside: <one short line>
```

- Use Yes and No when there are two real answers, and lettered options when there are more.
- Word each Yes/No question so "yes" accepts your recommended answer.
- "No" names the concrete alternative, never just the absence of "Yes".
- Make the case for each answer as someone who prefers it would, and give the recommended answer its real downside.

Each round the user answers reshapes the tree: settled decisions push the frontier outward and unblock questions that depended on them. Recompute the frontier and ask the next round. A question whose answer depends on another question still open in this round belongs to a _later_ round, not this one.

Finding _facts_ is your job, never the user's. When a frontier question needs a fact from the environment (filesystem, tools, etc.), dispatch a sub-agent to find it; don't ask the user for anything you could look up yourself. Don't block on it: a running exploration is an unsettled prerequisite, so only the questions downstream of it wait for the sub-agent to report; ask the rest of the frontier now. The _decisions_ are the user's: put each to them and wait.

The session is done when the frontier is empty: every branch of the design tree visited, nothing left silently assumed. Do not act on it until the user confirms you have reached a shared understanding.

## What comes next

Once the user confirms, ask which of these they want, and recommend one:

1. **Spec, then tickets**, for a bigger change: `/mattpocock-skills:to-spec`, then `/mattpocock-skills:to-tickets`.
2. **Tickets only**, for a small change: `/mattpocock-skills:to-tickets`.
3. **Stop here.**

Only the user can start those two skills, so give the exact command to type. Tell them to type it in this session: decisions that became neither a glossary term nor an ADR exist only in this conversation.

---

Adapted from `grilling` in [mattpocock/skills](https://github.com/mattpocock/skills) 1.3.1, under the MIT license in [LICENSE](LICENSE).
