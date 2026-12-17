# Status

Maintained by Claude. Last updated: 2026-12-17.

## Baseline

| Item | State |
|---|---|
| Branch | `main` at `73b7510` (2026-12-17): the Colonna redesign plus the rebased `claude/sum-007` … `sum-010` chain and the toolbar label fix. 10 commits ahead of `origin/main`, not pushed |
| Open branches | `redesign/colonna` and `claude/sum-007` … `sum-016` are merged. `backup/sum-010-pre-rebase` keeps the chain as it was before the rebase. `archive/*` local only, never push |
| Build | Debug build succeeds locally (2026-12-17) and with Xcode 27.1 on the GitHub `xcode-27` image |
| Unit tests | **180 passed** in 12 suites, 2 known issues (2026-12-17 local, `73b7510`) |
| UI tests | **59 run, all passed, 1 skipped** (2026-12-17 local: 29 `SumlineUITests` + 30 `SumlineScreenshotTests`, including the XCUI accessibility audits) |
| Warnings | 3 deprecations of `Text + Text` in `CalculatorDocumentView.swift`; no concurrency warnings |
| Coverage | 2026-12-02, unit + UI, branch `codex/sum-004-concurrency-warnings`: `Sumline/Core` 98.65% (1243/1260), whole app 68.67% (5359/7804). Unit tests alone at `d456fb4`: Core 98.72%, app 50.50%. Details in `CODEX_LOG.md`. |
| CI | Green on `main` since 2026-12-04: `runs-on: xcode-27` (Xcode 27.1, PR #1). Before that, `macos-latest` (macOS 26, Xcode 26.6) either never got a runner or could not read the Xcode 27 project. The UI test job from SUM-011 is on `main` locally but has not run on GitHub yet |
| Release | None. No tags. Ad-hoc signing only; not notarized |

## Active milestone

**M2 — Colonna redesign.** Merged into `main` (`a782dd7`) and pushed on 2026-12-13: notes sidebar, Settings, SumTools, context menus, undo for note changes. M1 (repository audit and baseline) closed with PR #1 on 2026-12-04.

## Blockers

- No Apple Developer ID certificate: notarized releases are not possible (D-017).
- Any release needs maintainer approval.

## Known problems

See [AUDIT.md](AUDIT.md) (written before the redesign): UI test job in CI added (SUM-011) but not yet run on GitHub, unverified manual accessibility (VoiceOver, keyboard only). [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md) was rewritten on the Colonna palette and components.

## Release readiness

Not ready: no versioned release, UI test job in CI never run on GitHub, accessibility not verified manually, README lacks screenshots.
