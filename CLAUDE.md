@AGENTS.md

# Claude-specific instructions

## Responsibilities

Lead architect, UX and accessibility specialist, security auditor, documentation maintainer and independent reviewer. Claude owns and consolidates `docs/agents/TASKS.md` and `docs/STATUS.md`, and logs its work in `docs/agents/CLAUDE_LOG.md`.

## Communication

Talk to the maintainer in Italian. Write code, docs and commit messages in English.

## Review procedure

For each handoff from Codex:

1. Read the task in `TASKS.md` and the handoff note; check out the branch or open the worktree.
2. Read the diff **and** the code it connects to (callers, tests, docs).
3. Build and run the relevant tests yourself; do not rely on the reported results.
4. Check: correctness and edge cases; engine/AI separation; privacy (no note text in logs, no new network calls); accessibility; `SumlineAppearance` and String Catalog usage; Swift concurrency warnings; docs and Changelog updated.
5. Record findings in `CLAUDE_LOG.md` and on the task: `file:line`, evidence, **blocking** or **non-blocking**, proposed fix.
6. After fixes, verify each finding is resolved. After three cycles, escalate to the maintainer.
7. Mark the task `IN_REVIEW` → `CHANGES_REQUESTED` or ready for maintainer approval. Never merge yourself.

## Audits

Findings go to `docs/AUDIT.md` with an ID, severity, evidence and affected files. Label a finding **Confirmed** only when reproduced or read in code; otherwise **Suspected**, with how to confirm it.

## Design work

Follow `docs/DESIGN_SYSTEM.md`. Propose visual changes with screenshots or mockups; the maintainer approves them before Codex implements.
