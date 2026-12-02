# Status

Maintained by Claude. Last updated: 2026-11-24.

## Baseline

| Item | State |
|---|---|
| Branch | `main` at `d456fb4`, pushed to `origin/main` on 2026-11-24 |
| Working tree | Clean after the agent documentation commit |
| Other branches | Feature branches already merged into `main`; `archive/*` local only, never push |
| Build | Debug build succeeds with Xcode 27.0 |
| Unit tests | **119 passed** (2026-11-24, ad-hoc signing) |
| UI tests | **13 passed** (2026-11-24, full scheme, 98.2 s; SUM-001) |
| Warnings | 10 Swift concurrency warnings (A-001), re-confirmed 2026-11-24 |
| Coverage | 2026-12-02, unit + UI, branch `codex/sum-004-concurrency-warnings`: `Sumline/Core` 98.65% (1243/1260), whole app 68.67% (5359/7804). Unit tests alone at `d456fb4`: Core 98.72%, app 50.50%. Details in `CODEX_LOG.md`. |
| CI | Unit tests **green** on the `xcode-27` hosted image (PR run 46916719435, 2026-12-02, branch `codex/sum-003-ci-xcode-27`, not merged). `main` still has the old workflow. UI tests in CI: SUM-011, not run yet |
| Release | None. No tags. Ad-hoc signing only; not notarized |

## Active milestone

**M1 — Repository audit and baseline.** Initialization done and the development phase approved by the maintainer on 2026-11-24. Agent docs merged into `main` and pushed.

## Blockers

- No Apple Developer ID certificate: notarized releases are not possible (D-017).
- CI on `main` works only after the SUM-003 branch is merged (A-003).
- Any release needs maintainer approval.

## Known problems

See [AUDIT.md](AUDIT.md): concurrency warnings, possible parser stack overflow on deep nesting, CI coverage, unverified accessibility, leftover Italian strings.

## Release readiness

Not ready: no versioned release, CI on GitHub unverified, accessibility not verified manually, README lacks screenshots. Full test suite (132 tests) green locally on 2026-11-24.
