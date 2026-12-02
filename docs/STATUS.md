# Status

Maintained by Claude. Last updated: 2026-12-17.

## Baseline

| Item | State |
|---|---|
| Branch | `main` at `a782dd7` (2026-12-13, merge of the Colonna redesign), in sync with `origin/main` |
| Open branches | `redesign/colonna` (merged). Not merged: the stacked chain `claude/sum-007` … `claude/sum-010` (8 commits from 2026-12-02: Italian string, test hygiene, issue templates, release build and plan, UI tests in CI, accessibility walkthrough), 34 commits behind `main`. `archive/*` local only, never push |
| Build | Debug build succeeds locally (2026-12-17) and with Xcode 27.1 on the GitHub `xcode-27` image |
| Unit tests | **180 passed** in 12 suites, 2 known issues (2026-12-17 local, `main` at `a782dd7`) |
| UI tests | Full suite last green before the final two redesign commits (2026-12-13). The 2026-12-17 run did not start: macOS timed out enabling automation mode, which needs local authorization |
| Warnings | 3 deprecations of `Text + Text` in `CalculatorDocumentView.swift`; no concurrency warnings |
| Coverage | 2026-12-02, unit + UI, branch `codex/sum-004-concurrency-warnings`: `Sumline/Core` 98.65% (1243/1260), whole app 68.67% (5359/7804). Unit tests alone at `d456fb4`: Core 98.72%, app 50.50%. Details in `CODEX_LOG.md`. |
| CI | Green on `main` since 2026-12-04: `runs-on: xcode-27` (Xcode 27.1, PR #1). Before that, `macos-latest` (macOS 26, Xcode 26.6) either never got a runner or could not read the Xcode 27 project. Unit tests only on `main`; the UI test job from SUM-011 has not run on GitHub yet |
| Release | None. No tags. Ad-hoc signing only; not notarized |

## Active milestone

**M2 — Colonna redesign.** Merged into `main` (`a782dd7`) and pushed on 2026-12-13: notes sidebar, Settings, SumTools, context menus, undo for note changes. M1 (repository audit and baseline) closed with PR #1 on 2026-12-04.

## Blockers

- No Apple Developer ID certificate: notarized releases are not possible (D-017).
- Any release needs maintainer approval.

## Known problems

See [AUDIT.md](AUDIT.md) (written before the redesign): UI tests not in CI (fix waiting in `claude/sum-011-ui-tests-ci`), unverified accessibility, leftover Italian strings. [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md) still describes the old palette.

## Release readiness

Not ready: no versioned release, no UI tests in CI, UI tests not re-run, accessibility not verified manually, README lacks screenshots.
