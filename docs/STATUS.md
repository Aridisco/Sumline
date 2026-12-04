# Status

Maintained by Claude. Last updated: 2026-12-04.

## Baseline

| Item | State |
|---|---|
| Branch | `main` at `d456fb4` (2026-11-24), in sync with `origin/main` |
| Open branches | `codex/sum-003-ci-xcode-27` (PR #1, open, not merged); `archive/*` local only, never push |
| Build | Debug build succeeds with Xcode 27.0 (local) and Xcode 27.1 (GitHub `xcode-27` image) |
| Unit tests | **119 passed** (2026-11-24 local; 2026-12-02 on GitHub, PR #1) |
| UI tests | 13 present; not run since 2026-11-24 |
| Warnings | 10 Swift concurrency warnings (A-001), also reported by Xcode 27.1 in CI |
| Coverage | Not measured |
| CI | On `main`: `macos-latest` still maps to macOS 26; the job waits for a runner and is cancelled after 15 minutes (runs on 2026-11-04 and 2026-11-24). PR #1 switches to `runs-on: xcode-27`; its run passed on 2026-12-02. Unit tests only |
| Release | None. No tags. Ad-hoc signing only; not notarized |

## Active milestone

**M1 — Repository audit and baseline.** Agent docs merged into `main` (`d456fb4`) and pushed on 2026-11-24. CI fix ready in PR #1, waiting for maintainer approval to merge.

## Blockers

- No Apple Developer ID certificate: notarized releases are not possible (D-017).
- CI on `main` stays red until PR #1 is merged (maintainer approval).

## Known problems

See [AUDIT.md](AUDIT.md): concurrency warnings, possible parser stack overflow on deep nesting, UI tests not in CI, unverified accessibility, leftover Italian strings.

## Release readiness

Not ready: no versioned release, CI not yet green on `main`, UI tests not re-run, accessibility not verified manually, README lacks screenshots.
