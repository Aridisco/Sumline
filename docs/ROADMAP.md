# Roadmap

Adapted on 2026-11-24 to the verified state. Days are working days after the maintainer approves the development phase. Task IDs refer to [agents/TASKS.md](agents/TASKS.md). Adoption targets are aspirations, never reported without real data.

## M1 — Audit and baseline (days 1–2)

Already done during initialization: build verified, 119 unit tests pass, first audit (AUDIT.md), docs and task registry.

Remaining:
- Run UI tests and record results (SUM-001).
- Measure engine coverage with `-enableCodeCoverage YES` (SUM-002).
- Check the latest GitHub Actions run (SUM-003).
- Full UX/accessibility walkthrough on a build (SUM-010).

**Done when:** UI test results, coverage number and CI state are recorded in STATUS.md, and the backlog is prioritized.

## M2 — Stability and calculation correctness (days 3–5)

- Fix concurrency warnings (SUM-004).
- Confirm and fix the parser depth risk (SUM-005).
- Calculation edge-case review with a golden test of the PRD acceptance note and Syntax.md examples (SUM-006).
- Remove Italian leftovers and the dead UI assertion (SUM-007, SUM-008).

**Done when:** zero compiler warnings, unit and UI tests pass, every Syntax.md example is covered by a test or listed as a gap, each fix reviewed by Claude.

## M3 — UX, accessibility, differentiation (days 6–7)

- Fix accessibility findings from SUM-010 (Codex implements after approval).
- Error bar size (A-007), rates age visible in the main window (needs a decision).
- Differentiation review: what Sumline does that Numi does not (templates, SumTools, compound units, engine-validated AI).

**Done when:** VoiceOver, keyboard-only, Increase Contrast, Reduce Motion and 24 pt checks pass; significant visual changes approved by the maintainer.

## M4 — Open-source infrastructure (days 8–9)

- Reliable CI on a runner with Xcode 27, UI tests attempted (SUM-003, SUM-011).
- Issue and pull request templates (SUM-012).
- Secret scanning: enable GitHub secret scanning/push protection (maintainer setting) (SUM-013).
- README screenshots by the maintainer (SUM-014).

**Done when:** CI green on `main`, templates in `.github/`, contributor docs reviewed.

## M5 — Stable public release (days 10–11)

- Reproducible release build from a clean clone via `scripts/release.sh` (SUM-015).
- Version and tag plan, release notes from CHANGELOG (SUM-016).
- Install instructions for an ad-hoc signed app (Gatekeeper: Privacy & Security › Open Anyway; see `docs/RELEASE_PLAN.md`).
- Final security and UX review by Claude; real-world testing by the maintainer.

**Done when:** a zip built from a tagged commit installs and runs on a clean Mac account; the maintainer approves publication. Never claim signing or notarization that has not been verified.

## M6 — Community and iteration (days 12–14)

- Announcement drafts and a triage process (labels, response expectations) (SUM-017).
- Fix confirmed user-reported bugs with regression tests.
- Long-term roadmap proposal.

Aspirational targets: one stable release, 25–50 genuine stars, 100 genuine downloads, feedback from 5–10 users, ≥ 80% engine coverage where measurable, no open critical security findings.

## Later (from earlier plans)

- Notes: folders, tag filter, pinned notes, trash, version history (data migration; decisions pending on trash duration and snapshot policy).
- Entry points: Spotlight, widget (App Group feasibility unknown without a team), quick-calc mini window on ⌃⌥N.
- Copyable diagnostics without note content; localization.
- PRD P1/P2: always-on-top window, explicit calculation mode for narrative lines, safe extensions. iCloud only with a paid developer account.
