# Task registry

Owned and consolidated by Claude. Codex reports progress in `CODEX_LOG.md`; Claude updates this file. One editor at a time.

Statuses: BACKLOG · READY · IN_PROGRESS · BLOCKED · IN_REVIEW · CHANGES_REQUESTED · DONE.
Priorities: P0 (blocks release or loses data) · P1 (this milestone) · P2 (soon) · P3 (later).

The maintainer approved the development phase on 2026-11-24. READY tasks can start once their owner claims them in their log.

## Tutti Task Board

This backlog is mirrored on the Tutti Task Board (Room `384b6165-c553-498d-865e-c37cc5b499d6`, Project `b406b3a4-c02a-4de8-826e-8199f2ec7a0c`, "SumLine"), initialized 2026-11-24 by Claude Code acting as PM/coordinator. Tutti is the operational interface; this file remains the persistent memory — keep both in sync. Tutti cannot assign Agents as task assignees (only human Room members), so "Owner" below is recorded in each Tutti card's description instead of the native assignee field, which is used only for Human-maintainer tasks. Native Tutti priority maps P0→urgent, P1→high, P2→medium, P3→low. Labels used: Engineering, Architecture, Security, Bug, Testing, Performance, UI/UX, Accessibility, Documentation, CI/CD, Release, Community, Review, plus milestone labels M1–M6.

## Summary

On 2026-12-04 the local stack (`claude/local-chain-2026-12-02`) and PR #3 were combined on `claude/sum-combined-2026-12-04`; every task marked IN_REVIEW below is in that pull request, waiting for the maintainer.

| ID | Title | Owner | Prio | Status | Milestone |
|---|---|---|---|---|---|
| SUM-000 | Agent documentation initialization | Claude | P1 | DONE | M1 |
| SUM-001 | Run UI tests and record results | Claude | P1 | DONE | M1 |
| SUM-002 | Measure test coverage | Codex | P2 | IN_REVIEW | M1 |
| SUM-003 | Verify CI on GitHub with Xcode 27 | Codex | P1 | DONE | M1/M4 |
| SUM-004 | Fix Swift concurrency warnings | Codex | P1 | IN_REVIEW | M2 |
| SUM-005 | Confirm and guard parser nesting depth | Codex | P1 | IN_REVIEW | M2 |
| SUM-006 | Golden tests for Syntax.md and PRD examples | Codex | P1 | IN_REVIEW | M2 |
| SUM-007 | Remove Italian UI string | Claude | P2 | IN_REVIEW | M2 |
| SUM-008 | Replace dead "Input rapido" UI assertion; rename `numa-` temp file | Claude | P3 | IN_REVIEW | M2 |
| SUM-009 | Review open questions of the "high value" plan against code | Claude | P2 | IN_REVIEW | M1 |
| SUM-010 | Manual UX and accessibility walkthrough | Claude | P1 | IN_REVIEW | M1/M3 |
| SUM-011 | UI tests in CI | Claude | P2 | IN_REVIEW | M4 |
| SUM-012 | Issue and pull request templates | Claude | P2 | IN_REVIEW | M4 |
| SUM-013 | Secret scanning and push protection | Maintainer | P2 | BACKLOG | M4 |
| SUM-014 | README screenshots (light and dark) | Maintainer | P1 | BACKLOG | M4 |
| SUM-015 | Reproducible release build from a clean clone | Claude | P1 | IN_REVIEW | M5 |
| SUM-016 | Versioning, tag and release notes plan | Claude | P1 | IN_REVIEW | M5 |
| SUM-017 | Announcement drafts and issue-triage process | Claude | P2 | IN_PROGRESS | M6 |
| SUM-018 | Final security and UX review before release | Claude | P1 | BACKLOG | M5 |
| SUM-019 | Real-world testing on a clean Mac account | Maintainer | P1 | BACKLOG | M5 |
| SUM-020 | Public release approval and publication | Maintainer | P0 | BACKLOG | M5 |
| SUM-021 | Publish announcement and engage with early community | Maintainer | P2 | BACKLOG | M6 |
| SUM-022 | Fix confirmed user-reported bugs with regression tests | Codex | P2 | BACKLOG | M6 |
| SUM-023 | Long-term roadmap proposal | Claude | P3 | BACKLOG | M6 |
| SUM-030 | Decide and implement error-bar text scaling | Claude/Codex | P3 | BACKLOG | M3 |
| SUM-031 | Differentiation review versus Numi | Claude | P2 | BACKLOG | M3 |
| SUM-032 | Fix confirmed accessibility findings A-010, A-011 | Claude/Codex | P2 | READY | M3 |
| SUM-033 | Remove `get-task-allow` from release builds (A-016) | Codex | P1 | READY | M5 |
| SUM-034 | Escape backticks in Markdown export (A-015) | Codex | P3 | READY | M6 |

## Details

### SUM-000 · Agent documentation initialization
- **Owner:** Claude · **Reviewer:** Maintainer · **Prio:** P1 · **Status:** DONE
- **Description:** Create AGENTS, CLAUDE, CONTRIBUTING, SECURITY, CHANGELOG and `docs/` context, status, audit and agent files; update README.
- **Files:** root Markdown files, `docs/`, `docs/agents/`. No source code.
- **Acceptance:** Files exist, contain only verified facts or clearly marked unknowns, no secrets or private data.
- **Branch/commit:** `docs/agent-setup`, merged into `main` as `d456fb4` and pushed on 2026-11-24.
- **Tests/review:** Unit tests run for the baseline (119 passed). Approved by the maintainer on 2026-11-24.

### SUM-001 · Run UI tests and record results
- **Owner:** Claude (reassigned from Codex, run on 2026-11-24) · **Reviewer:** Maintainer · **Depends on:** —
- **Description:** Run the full scheme (`xcodebuild … test` without `-only-testing`) when the Mac is free; record pass/fail per test.
- **Files:** none (results in `CLAUDE_LOG.md`).
- **Acceptance:** Results logged with date and commit; failures turned into tasks.
- **2026-11-24 (Claude) · DONE:** Full scheme run on `main` at `d456fb4`, macOS 27.2.1 / Xcode 27.0. `** TEST SUCCEEDED **`: 132 tests, 0 failures, 0 skipped (119 unit + 13 UI; UI suite 98.2 s). No failures, so no new tasks. Warnings unchanged at 10 (A-001). Per-test results and the exact command are in `CLAUDE_LOG.md`.

### SUM-002 · Measure test coverage
- **Owner:** Codex · **Reviewer:** Claude · **Depends on:** —
- **Description:** Run unit tests with `-enableCodeCoverage YES`; report line coverage for `Sumline/Core` and overall via `xcrun xccov`.
- **Acceptance:** Numbers recorded in `CODEX_LOG.md` and STATUS; no invented figures.
- **2026-12-02 (Claude, for Codex) · IN_REVIEW:** 119 unit tests pass. Line coverage: `Sumline/Core` 98.72% (1230/1246), whole app 50.50% (3934/7790). Command and per-file gaps in `CODEX_LOG.md`.

### SUM-003 · Verify CI on GitHub with Xcode 27
- **Owner:** Codex · **Reviewer:** Claude · **Depends on:** maintainer approval to push or read Actions
- **Description:** Check the latest Actions run; if the runner lacks Xcode 27, propose a pinned image.
- **Files:** `.github/workflows/ci.yml`.
- **Acceptance:** CI state documented; any workflow change green on a branch before merge.
- **Status:** DONE. On `main`, `macos-latest` (still macOS 26) never got a runner: runs on 2026-11-04 and 2026-11-24 were cancelled after 15 minutes. A run on 2026-12-04 did get one, with Xcode 26.6, and failed with `Unable to read project 'Sumline.xcodeproj'`. PR #1 (`codex/sum-003-ci-xcode-27`, `11aa9b8`) sets `runs-on: xcode-27` and drops the manual `xcode-select` step; its run on 2026-12-02 used Xcode 27.1 on the `xcode-27-arm64` image and passed 119 unit tests in about 2 minutes.
- **Review (Claude, 2026-12-04):** diff and job log read; no findings. Non-blocking: no `CODEX_LOG.md` entry or handoff note for this task yet.
- **Merge:** approved by the maintainer and merged on 2026-12-04 as `730374f`; the first `main` run on `xcode-27` passed (119 unit tests).

### SUM-004 · Fix Swift concurrency warnings
- **Owner:** Codex · **Reviewer:** Claude · **Finding:** A-001
- **Files:** `Sumline/UI/SumlineSettings.swift`, `Sumline/UI/WaveSampleView.swift`.
- **Acceptance:** Build with zero Swift warnings from app sources; unit tests pass; no behavior change.

### SUM-005 · Confirm and guard parser nesting depth
- **Owner:** Codex · **Reviewer:** Claude · **Finding:** A-002
- **Files:** `Sumline/Core/ExpressionParser.swift`, `Sumline/Core/CalculatorError.swift`, `SumlineTests/`.
- **Acceptance:** A test with 10,000 nested parentheses runs without crashing; if a guard is needed, it returns a clear English error and normal nesting still works.

### SUM-006 · Golden tests for Syntax.md and PRD examples
- **Owner:** Codex · **Reviewer:** Claude · **Depends on:** SUM-004
- **Description:** Parameterized test covering every example in `docs/Syntax.md` and the PRD acceptance note (§17).
- **Acceptance:** Each example has an expected result or is listed as a documented gap.

### SUM-007 · Remove Italian UI string
- **Owner:** Claude (reassigned by the maintainer on 2026-12-02) · **Reviewer:** Codex or maintainer · **Finding:** A-005
- **Files:** `Sumline/UI/CalculatorWorkspaceView.swift:412`, `Localizable.xcstrings`.
- **Acceptance:** English message in the String Catalog; no Italian strings in app sources (`grep` check).
- **Branch:** `claude/sum-007-italian-string` (worktree `../Sumline-SUM-007`), stacked on `codex/sum-004-concurrency-warnings` (SUM-004…006, not in `main` yet).

### SUM-008 · Test hygiene
- **Owner:** Claude (reassigned by the maintainer on 2026-12-02) · **Reviewer:** Maintainer · **Findings:** A-005, A-006
- **Files:** `SumlineUITests/SumlineUITests.swift:19`, `SumlineTests/SumlineTests.swift:598`.
- **Acceptance:** No assertion that cannot fail; no `numa` names in tests.
- **2026-12-02 (Claude) · IN_REVIEW:** Dead assertion removed and the test renamed `testLaunchShowsCalculationWorkspace`; temp file renamed `sumline-unreadable-…`. Branch `claude/sum-008-test-hygiene`, stacked on SUM-007. UI test compiled, not run.

### SUM-009 · Close the "high value" plan
- **Owner:** Claude · **Reviewer:** Maintainer
- **Description:** Compare subtotal, exports, user functions and templates in code with the plan's open questions (`total` without `subtotal`, Markdown format, multi-argument functions, note vs global precedence). The 13 built-in templates exist in `BuiltInTemplates.json`; check each evaluates without errors.
- **Acceptance:** Each question answered from code or raised to the maintainer; DECISIONS updated.
- **2026-12-02 (Claude) · IN_REVIEW:** All four answered from code and existing tests, recorded as D-019. Templates already covered by `builtInsEvaluate` (passes). One question raised to the maintainer: plain lines in the Markdown export. Docs only; branch `claude/sum-009-high-value-plan`.

### SUM-010 · Manual UX and accessibility walkthrough
- **Owner:** Claude · **Reviewer:** Maintainer · **Finding:** A-004
- **Description:** VoiceOver, keyboard only, Increase Contrast, Reduce Motion, 24 pt, 100+ line note, light/dark. Screenshots as evidence.
- **Acceptance:** Findings in AUDIT.md with severity; tasks created for confirmed issues.
- **2026-12-02 (Claude) · IN_REVIEW (partial):** Automated audit, screenshots, 24 pt and 120-line checks done; see A-004 update. Confirmed findings A-010/A-011 → SUM-032; A-012/A-013 Suspected. VoiceOver listening, keyboard-only, live Increase Contrast and Reduce Motion are left to the maintainer (checklist in A-004); system settings were not changed.

### SUM-011 · UI tests in CI
- **Owner:** Codex · **Reviewer:** Claude · **Depends on:** SUM-003
- **Description:** Once a runner is confirmed, extend `.github/workflows/ci.yml` to also run the 13 `SumlineUITests` (offline, `SUMLINE_UI_TESTING=1`, temporary notes file).
- **Acceptance:** CI green on a branch for both unit and UI tests before merge.
- **2026-12-02 (Claude) · IN_REVIEW (CI run pending):** `ci.yml` gets a `UI tests` step (`-only-testing:SumlineUITests`, result bundle uploaded on failure). The same command passes locally: 13/13 in 97 s. Acceptance needs a push and a pull request, which need maintainer approval. Branch `claude/sum-011-ui-tests-ci`.

### SUM-012 · Issue and pull request templates
- **Owner:** Codex · **Reviewer:** Claude
- **Description:** Add `.github/ISSUE_TEMPLATE/` (bug report, feature request) and `.github/pull_request_template.md`, linked from CONTRIBUTING.md.
- **Acceptance:** Templates present and referenced.
- **2026-12-02 (Claude) · IN_REVIEW:** Added bug report, feature request, `config.yml` (security link) and PR checklist; linked from CONTRIBUTING.md. YAML parsed locally; rendering on GitHub is only visible after a push. Branch `claude/sum-012-github-templates`.

### SUM-013 · Secret scanning and push protection
- **Owner:** Maintainer · **Reviewer:** Claude
- **Description:** Enable GitHub secret scanning and push protection in repository settings.
- **Acceptance:** Both shown enabled in repository security settings; STATUS.md updated.

### SUM-014 · README screenshots (light and dark)
- **Owner:** Maintainer · **Reviewer:** Claude
- **Description:** Capture and add light/dark screenshots of the current app to README.md.
- **Acceptance:** At least one light and one dark screenshot of a real build committed and shown in README.

### SUM-015 · Reproducible release build from a clean clone
- **Owner:** Codex · **Reviewer:** Claude · **Depends on:** SUM-004, SUM-005, SUM-006, SUM-007, SUM-008
- **Description:** Verify `scripts/release.sh` produces a working ad-hoc signed zip from a clean clone.
- **Acceptance:** Zip from a tagged commit installs and runs on a clean Mac account (Gatekeeper: Privacy & Security › Open Anyway).
- **2026-12-02 (Claude) · IN_REVIEW (partial):** From a clean clone the script builds `dist/Sumline-1.0.zip` (ad-hoc, arm64, macOS 27.0 minimum, version 1.0 build 1, 0 warnings). Found and fixed A-009 (zip broke the signature with `unzip`). Remaining for the maintainer: a tag (SUM-016) and the clean-account install, which is SUM-019. Branch `claude/sum-015-release-build`.

### SUM-016 · Versioning, tag and release-notes plan
- **Owner:** Claude · **Reviewer:** Maintainer · **Depends on:** SUM-015
- **Description:** Version/tag scheme, release notes from CHANGELOG.md, ad-hoc install instructions (no notarization, D-017).
- **Acceptance:** Plan approved by the maintainer; no unverified signing/notarization claims.
- **2026-12-02 (Claude) · IN_REVIEW:** Proposal in `docs/RELEASE_PLAN.md`. Decision needed: first version `0.1.0` (recommended) or `1.0.0`. Corrected the outdated "right-click › Open" install advice (removed in macOS 15). Branch `claude/sum-016-release-plan`.

### SUM-017 · Announcement drafts and issue-triage process
- **Owner:** Claude (drafts) / Maintainer (approves, posts) · **Reviewer:** Maintainer · **Depends on:** SUM-020
- **Description:** Draft announcement text and a written issue-triage process (labels, response-time expectations).
- **Acceptance:** Draft and process approved by the maintainer before any public posting.
- **2026-12-04 (Claude):** triage process proposed in `docs/TRIAGE.md` (labels, expectations, issue → task). Announcement drafts wait for SUM-020.

### SUM-018 · Final security and UX review before release
- **Owner:** Claude · **Reviewer:** Maintainer · **Depends on:** SUM-010, SUM-004, SUM-005, SUM-015
- **Description:** Combine AUDIT.md and SUM-010 findings against the release candidate; confirm no open Critical/High findings without an accepted risk note.
- **Acceptance:** AUDIT.md clean of unacknowledged Critical/High findings; go/no-go summary for the maintainer.

### SUM-019 · Real-world testing on a clean Mac account
- **Owner:** Maintainer · **Reviewer:** Claude · **Depends on:** SUM-015
- **Description:** Install the release-candidate zip on a clean account and use the app for real day-to-day work.
- **Acceptance:** No data loss or crash; PRD acceptance scenarios pass; bugs filed as new tasks.

### SUM-020 · Public release approval and publication
- **Owner:** Maintainer · **Depends on:** SUM-016, SUM-018, SUM-019
- **Description:** Go/no-go decision, tag, publish the GitHub release with notes and the signed zip, confirm an external install.
- **Acceptance:** Tag pushed, release published, install verified outside the maintainer's main dev Mac.

### SUM-021 · Publish announcement and engage with early community
- **Owner:** Maintainer · **Reviewer:** Claude · **Depends on:** SUM-017, SUM-020
- **Description:** Post the approved announcement, respond to feedback, track real (never fabricated) adoption signals.
- **Acceptance:** Announcement posted; triage process followed; STATUS.md reflects only verified numbers.

### SUM-022 · Fix confirmed user-reported bugs with regression tests
- **Owner:** Codex · **Reviewer:** Claude · **Depends on:** SUM-021
- **Description:** Ongoing: fix each maintainer/Claude-confirmed bug report with a regression test.
- **Acceptance:** Each fix references the report and includes a regression test.

### SUM-023 · Long-term roadmap proposal
- **Owner:** Claude · **Reviewer:** Maintainer · **Depends on:** SUM-020, real usage from SUM-021/SUM-022
- **Description:** Proposal drawing on ROADMAP.md "Later" section (notes folders/tags/trash/versions, Spotlight/widget, diagnostics, localization, iCloud only with a paid account).
- **Acceptance:** Phased proposal with open questions, reviewed by the maintainer; no roadmap commitment without approval.

### SUM-030 · Decide and implement error-bar text scaling
- **Owner:** Claude (decision) / Codex (implementation) · **Reviewer:** Maintainer · **Finding:** A-007
- **Description:** `UI/CalculatorDocumentView.swift:85` uses a fixed `.callout` font that does not follow the editor size setting; decide whether it should, consistent with DESIGN_SYSTEM.md.
- **Acceptance:** Either the bar scales with the editor size, or the decision to keep it fixed is recorded with a rationale.

### SUM-031 · Differentiation review versus Numi
- **Owner:** Claude · **Reviewer:** Maintainer
- **Description:** Short, verifiable write-up of what Sumline does that Numi does not (templates, SumTools, compound units, engine-validated on-device AI), to inform README positioning.
- **Acceptance:** Written summary with concrete examples, no unverified marketing claims; reviewed by the maintainer.

### SUM-032 · Fix confirmed accessibility findings
- **Owner:** Claude or Codex · **Reviewer:** Maintainer · **Findings:** A-010, A-011
- **Description:** Accessibility labels for the two gallery text fields; accent-colored text to at least 4.5:1 (color choice approved by the maintainer first).
- **Acceptance:** Audit reports no description issue for the fields; every accent text ≥ 4.5:1; tests pass.

### SUM-033 · Remove `get-task-allow` from release builds
- **Owner:** Codex · **Reviewer:** Claude · **Finding:** A-016
- **Files:** new `Sumline/Sumline.entitlements`, `Sumline.xcodeproj/project.pbxproj` (Release), `scripts/release.sh`.
- **Acceptance:** the zip from `release.sh` has app-sandbox, network client and user-selected read-write, and no `get-task-allow`; the script fails if either check breaks.

### SUM-034 · Escape backticks in Markdown export
- **Owner:** Codex · **Reviewer:** Claude · **Finding:** A-015
- **Files:** `Sumline/Notes/NoteExport.swift`, `SumlineTests/`.
- **Acceptance:** a line with backticks exports as valid inline code; test added.

