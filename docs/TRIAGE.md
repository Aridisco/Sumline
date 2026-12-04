# Issue triage

Proposed by Claude on 2026-12-04 (SUM-017); the maintainer approves before it is announced in CONTRIBUTING.md.

## Labels

| Label | Meaning |
|---|---|
| `bug` | Wrong result, crash, or behavior that differs from `docs/Syntax.md` |
| `enhancement` | New syntax, unit or feature |
| `syntax` | Anything about how a line is read (with `bug` or `enhancement`) |
| `accessibility` | VoiceOver, keyboard, contrast, motion, text size |
| `rates` | ECB or CoinGecko data |
| `needs-info` | Waiting for the reporter; closed after 30 days without an answer |
| `good first issue` | Small, well described, with a pointer to the code |
| `wontfix` / `duplicate` | Closed with a one-line reason or a link |

GitHub creates `bug`, `enhancement`, `good first issue`, `wontfix` and `duplicate` by default; the maintainer adds the others.

## Expectations

- Volunteer project: no guaranteed response time. Aim to label new issues within a week.
- Priority: data loss and crashes first, then wrong results, then everything else (same P0–P3 scale as TASKS.md).
- Every confirmed bug fix comes with a regression test; the issue links the pull request.
- Never ask reporters for whole notes: a minimal line is enough. Never copy note text from issues into logs or test fixtures without the reporter's consent.
- Security reports follow SECURITY.md and are not discussed in public issues.

## From issue to task

An accepted issue that needs real work gets a `SUM-###` task in `docs/agents/TASKS.md` with a link to the issue, so agents and the maintainer track it in one place.
