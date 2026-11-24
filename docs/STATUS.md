# Status

Maintained by Claude. Last updated: 2026-11-24.

## Baseline

| Item | State |
|---|---|
| Branch | `main` at `c5016cf` (2026-11-09), 5 commits ahead of `origin/main`, not pushed |
| Working tree | Clean; agent documentation on branch `docs/agent-setup` |
| Other branches | Feature branches already merged into `main`; `archive/*` local only, never push |
| Build | Debug build succeeds with Xcode 27.0 |
| Unit tests | **119 passed** (2026-11-24, ad-hoc signing) |
| UI tests | 13 present; not run on 2026-11-24 |
| Warnings | 10 Swift concurrency warnings (A-001) |
| Coverage | Not measured |
| CI | Unit tests only; latest GitHub run not checked |
| Release | None. No tags. Ad-hoc signing only; not notarized |

## Active milestone

**M1 — Repository audit and baseline.** Initialization done and the development phase approved by the maintainer on 2026-11-24. Agent docs committed on branch `docs/agent-setup` (not merged into `main`, not pushed).

## Blockers

- No Apple Developer ID certificate: notarized releases are not possible (D-017).
- Pushing the 5 local commits and any release need maintainer approval.

## Known problems

See [AUDIT.md](AUDIT.md): concurrency warnings, possible parser stack overflow on deep nesting, CI coverage, unverified accessibility, leftover Italian strings.

## Release readiness

Not ready: no versioned release, CI on GitHub unverified, UI tests not re-run, accessibility not verified manually, README lacks screenshots.
