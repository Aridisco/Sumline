# Status

Maintained by Claude. Last updated: 2026-12-18.

## Baseline

| Item | State |
|---|---|
| Branch | `main` at `3332946`, pushed to `origin/main` on 2026-12-18. Contains SUM-007…016 and SUM-033…038 |
| Open branches | Task branches `claude/*` for SUM-007…016 and SUM-033…038 are merged. `backup/sum-010-pre-rebase` keeps the chain as it was before the rebase. `archive/*` local only, never push |
| Build | Debug build succeeds locally with 0 compiler warnings (2026-12-18) and with Xcode 27.1 on the GitHub `xcode-27` image |
| Unit tests | **187 passed** in 13 suites, 2 known issues (2026-12-18 local, `3332946`) |
| UI tests | **63 run, 62 passed, 1 skipped, 0 failed** (2026-12-18 local, `3332946`, Mac in dark mode, including the XCUI accessibility audits). Needs Automation Mode authentication on this Mac |
| Warnings | None from app sources (the `Text + Text` deprecations were fixed in SUM-035) |
| Coverage | 2026-12-02, unit + UI, branch `codex/sum-004-concurrency-warnings`: `Sumline/Core` 98.65% (1243/1260), whole app 68.67% (5359/7804). Unit tests alone at `d456fb4`: Core 98.72%, app 50.50%. Details in `CODEX_LOG.md`. |
| CI | Run 50255645085 on `3332946` (2026-12-18): unit tests and all 30 `SumlineScreenshotTests` green, so the light-mode contrast failures are gone (SUM-033). One UI failure, `testEditorMenuHasWritingToolsAndServices`: its CI skip never ran because `CI` did not reach the test runner. `ci.yml` now sets `TEST_RUNNER_CI`; the run after that change is the next check |
| Release | None. No tags. Ad-hoc signing only; not notarized |

## Active milestone

**M2 — Colonna redesign.** Merged into `main` (`a782dd7`) and pushed on 2026-12-13: notes sidebar, Settings, SumTools, context menus, undo for note changes. M1 (repository audit and baseline) closed with PR #1 on 2026-12-04.

## Blockers

- No Apple Developer ID certificate: notarized releases are not possible (D-017).
- Any release needs maintainer approval.

## Known problems

See [AUDIT.md](AUDIT.md) (pre-redesign entries re-checked on 2026-12-17): manual accessibility (VoiceOver, keyboard only) still unverified, A-012 Resolved on 2026-12-18 from the live accessibility tree (spoken VoiceOver not listened to). The contrast audit is skipped on 1x screens such as the CI runner (SUM-033). SUM-039…041 (editor menu items, one Fix behavior, chip anchor) are done. [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md) matches `SumlineAppearance.swift`.

## Release readiness

Not ready: no versioned release, accessibility not verified manually, README lacks screenshots.
