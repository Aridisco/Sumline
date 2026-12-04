# Status

Maintained by Claude. Last updated: 2026-12-04.

## Baseline

| Item | State |
|---|---|
| Branch | `main` at `4d608b8` (2026-12-04, PR #2). Combined work for SUM-002…012, 015…017 on `claude/sum-combined-2026-12-04`, waiting for review |
| Open branches | `claude/sum-combined-2026-12-04` (new PR), `claude/local-chain-2026-12-02` and `claude/project-thread-fe2m0l` (PR #3) kept as references; `archive/*` local only, never push |
| Build | Debug build succeeds with Xcode 27.0 (maintainer's Mac) and Xcode 27.1 (GitHub `xcode-27` image) |
| Unit tests | `main`: 119 passed. PR #3 branch: 122 passed in CI on 2026-12-04 |
| UI tests | 13 passed (2026-12-02, local stack; 2026-12-04, GitHub `xcode-27`, SUM-001 thread) |
| Warnings | `main`: 10 concurrency warnings (A-001). Fixed on the review branch: 0 warnings from app sources (CI, 2026-12-04) |
| Coverage | Unit tests, CI 2026-12-04 (PR #3): app 50.5%, `Sumline/Core` 98.4%. Unit + UI, local 2026-12-02: app 68.7%, Core 98.7% |
| CI | Green on `main` since 2026-12-04 (`runs-on: xcode-27`). The review branch adds UI tests and a coverage summary |
| Release | None. No tags. Ad-hoc signing only; not notarized. Release builds carry `get-task-allow` (A-016) |

## Active milestone

**M2 — Stability and calculation correctness**, with M4/M5 groundwork (templates, UI tests in CI, release plan) in the same review branch.

## Blockers

- No Apple Developer ID certificate: notarized releases are not possible (D-017).
- Merges, tags and releases need maintainer approval.
- Manual VoiceOver and keyboard-only checks (A-004) need the maintainer, about 10 minutes.

## Known problems

See [AUDIT.md](AUDIT.md): accessibility findings A-010…A-013, error bar size (A-007), backticks in Markdown export (A-015), debug entitlement in release builds (A-016).

## Release readiness

Not ready: no versioned release, manual accessibility checks open, A-016 open, README lacks screenshots.
