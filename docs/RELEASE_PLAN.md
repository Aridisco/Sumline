# Release plan

Proposal for SUM-016 (2026-12-02). Needs maintainer approval; nothing here is tagged or published yet.

## Versions and tags

- Semantic versioning, tags `vMAJOR.MINOR.PATCH` on `main`, annotated (`git tag -a v0.1.0 -m "Sumline 0.1.0"`).
- `MARKETING_VERSION` equals the tag without `v`. `CURRENT_PROJECT_VERSION` goes up by one for every published build, including re-builds of the same version.
- Today the project says `1.0` (build `1`). **Decision for the maintainer:** first public release as `1.0.0` (matches the project, signals "stable") or `0.1.0` (signals early, leaves room for breaking syntax or notes-format changes). Recommendation: `0.1.0` while D-017 means unsigned-by-Apple, ad-hoc builds and before SUM-019 real-world testing.

## Steps for one release

1. All tasks for the milestone merged into `main`; unit and UI tests green locally; CI green if a runner exists (SUM-003).
2. Move the `Unreleased` entries in `CHANGELOG.md` under `## [x.y.z] — YYYY-MM-DD`; set `MARKETING_VERSION` and bump `CURRENT_PROJECT_VERSION`. One commit: `Release x.y.z`.
3. Tag that commit; build from a clean clone of the tag with `scripts/release.sh`; record the zip's SHA-256.
4. Install from the zip on a clean account (SUM-019).
5. With maintainer approval: push the tag and publish the GitHub release with the zip, its SHA-256, the changelog section and the install steps below.

## Release notes template

```
## Sumline x.y.z

<two lines on what matters most>

### Added / Changed / Fixed
<copied from CHANGELOG.md>

### Install
Requires macOS 27 or later on Apple silicon.
1. Download Sumline-x.y.z.zip and open it; move Sumline to Applications.
2. Open Sumline. macOS says it can't verify the developer: click Done.
3. Open System Settings › Privacy & Security, scroll to Security, click Open Anyway next to Sumline, and confirm with your password.
This build is ad-hoc signed, not notarized: Sumline has no paid Apple Developer account (D-017).

SHA-256: <hash>
```

## What not to claim

- No "signed" or "notarized" wording until a Developer ID build is verified with `spctl --assess`.
- Since macOS 15, Control-click › Open no longer bypasses Gatekeeper; the only route is Open Anyway in Privacy & Security ([Apple](https://developer.apple.com/news/?id=saqachfa)). Confirm the exact dialog text on macOS 27 during SUM-019.
