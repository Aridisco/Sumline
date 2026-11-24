# Handoff protocol

## Latest updates

- Claude: [CLAUDE_LOG.md](CLAUDE_LOG.md) — 2026-11-24, initialization.
- Codex: [CODEX_LOG.md](CODEX_LOG.md) — no entries yet.

## When handing off

Add an entry to your own log with:

```
## YYYY-MM-DD · SUM-### · <short title>
- Branch / worktree / commit:
- What changed (files):
- Tests run and results (command, pass/fail counts):
- Not done or not verified:
- Open questions / decisions needed:
- Next owner and requested action: (review, fix, approve)
```

Then mention the other agent in Tutti with Big @, linking the log entry and the task. Do not rely on the other agent having seen your conversation.

## When receiving

1. Read the entry and the task; check out the branch or worktree.
2. Verify claims yourself (build, tests, diff) before acting on them.
3. Reply in your own log; Claude updates `TASKS.md` status.

## Rules

- One owner per task at a time; ownership changes only through a handoff entry.
- Never edit files owned by an in-progress task of the other agent without agreeing first.
- Central files (`TASKS.md`, `STATUS.md`) are edited by Claude only; Codex proposes changes in its log.
- Disagreements after three review cycles go to the maintainer.
- Nothing is merged, pushed or released without the maintainer's explicit approval.
