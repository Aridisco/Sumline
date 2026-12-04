# Status

Maintained by Claude. Last updated: 2026-12-04.

## Baseline

| Item | State |
|---|---|
| Branch | `main` at `730374f` (2026-12-04, merge of PR #1), in sync with `origin/main` |
| Open branches | `codex/sum-003-ci-xcode-27` (PR #1, merged); `archive/*` local only, never push |
| Build | Debug build succeeds with Xcode 27.0 (local) and Xcode 27.1 (GitHub `xcode-27` image) |
| Unit tests | **119 passed** (2026-11-24 local; 2026-12-04 on GitHub, `main` at `730374f`) |
| UI tests | 13 present; not run since 2026-11-24 |
| Warnings | 10 Swift concurrency warnings (A-001), also reported by Xcode 27.1 in CI |
| Coverage | Not measured |
| CI | Green on `main` since 2026-12-04: `runs-on: xcode-27` (Xcode 27.1, PR #1). Before that, `macos-latest` (macOS 26, Xcode 26.6) either never got a runner or could not read the Xcode 27 project. Unit tests only |
| Release | None. No tags. Ad-hoc signing only; not notarized |

## Active milestone

**M1 — Repository audit and baseline.** Agent docs merged into `main` (`d456fb4`) and pushed on 2026-11-24. CI fixed by PR #1, merged on 2026-12-04.

## Blockers

- No Apple Developer ID certificate: notarized releases are not possible (D-017).
- CI on `main` works only after the SUM-003 branch is merged (A-003).
- Any release needs maintainer approval.

## Known problems

See [AUDIT.md](AUDIT.md): concurrency warnings, possible parser stack overflow on deep nesting, UI tests not in CI, unverified accessibility, leftover Italian strings.

## Release readiness

Not ready: no versioned release, no UI tests in CI, UI tests not re-run, accessibility not verified manually, README lacks screenshots.
