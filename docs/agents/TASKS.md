# Task registry

Owned and consolidated by Claude. Codex reports progress in `CODEX_LOG.md`; Claude updates this file. One editor at a time.

Statuses: BACKLOG · READY · IN_PROGRESS · BLOCKED · IN_REVIEW · CHANGES_REQUESTED · DONE.
Priorities: P0 (blocks release or loses data) · P1 (this milestone) · P2 (soon) · P3 (later).

The maintainer approved the development phase on 2026-11-24. READY tasks can start once their owner claims them in their log.

## Summary

SUM-003…006 are merged into `main` (CI fix in PR #1; warnings, parser depth and golden tests with the Colonna redesign merge `a782dd7`).

| ID | Title | Owner | Prio | Status | Milestone |
|---|---|---|---|---|---|
| SUM-000 | Agent documentation initialization | Claude | P1 | DONE | M1 |
| SUM-001 | Run UI tests and record results | Claude | P1 | DONE | M1 |
| SUM-002 | Measure test coverage | Codex | P2 | DONE | M1 |
| SUM-003 | Verify CI on GitHub with Xcode 27 | Codex | P1 | DONE | M1/M4 |
| SUM-004 | Fix Swift concurrency warnings | Codex | P1 | DONE | M2 |
| SUM-005 | Confirm and guard parser nesting depth | Codex | P1 | DONE | M2 |
| SUM-006 | Golden tests for Syntax.md and PRD examples | Codex | P1 | DONE | M2 |
| SUM-007 | Remove Italian UI string | Claude | P2 | IN_REVIEW | M2 |
| SUM-008 | Replace dead "Input rapido" UI assertion; rename `numa-` temp file | Claude | P3 | IN_REVIEW | M2 |
| SUM-009 | Review open questions of the "high value" plan against code | Claude | P2 | IN_REVIEW | M1 |
| SUM-010 | Manual UX and accessibility walkthrough | Claude | P1 | READY | M1/M3 |
| SUM-011 | UI tests in CI | Codex | P2 | BACKLOG | M4 |
| SUM-012 | Issue and pull request templates | Codex | P2 | BACKLOG | M4 |
| SUM-013 | Secret scanning and push protection | Maintainer | P2 | BACKLOG | M4 |
| SUM-014 | README screenshots (light and dark) | Maintainer | P1 | BACKLOG | M4 |
| SUM-015 | Reproducible release build from a clean clone | Codex | P1 | BACKLOG | M5 |
| SUM-016 | Versioning, tag and release notes plan | Claude | P1 | BACKLOG | M5 |
| SUM-017 | Feedback and issue-triage process | Claude | P2 | BACKLOG | M6 |

## Details

### SUM-000 · Agent documentation initialization
- **Owner:** Claude · **Reviewer:** Maintainer · **Prio:** P1 · **Status:** DONE
- **Description:** Create AGENTS, CLAUDE, CONTRIBUTING, SECURITY, CHANGELOG and `docs/` context, status, audit and agent files; update README.
- **Files:** root Markdown files, `docs/`, `docs/agents/`. No source code.
- **Acceptance:** Files exist, contain only verified facts or clearly marked unknowns, no secrets or private data.
- **Branch/commit:** `docs/agent-setup`, merged into `main` as `d456fb4` and pushed on 2026-11-24.
- **Tests/review:** Unit tests run for the baseline (119 passed). Approved by the maintainer on 2026-11-24.

### SUM-001 · Run UI tests and record results
- **Owner:** Claude · **Reviewer:** Maintainer · **Status:** DONE (2026-12-04)
- **Description:** Run the UI tests and record pass/fail per test. Run on the GitHub-hosted `xcode-27` runner instead of the maintainer's Mac, because the tests take over the screen and overwrite the system pasteboard.
- **Result:** 13/13 passed in 161 s on macOS 27.0.1, Xcode 27.1, ad-hoc signing (commit `06d3986`, run 47397686675, attempt 2; attempt 1 was cancelled because no runner was acquired within 15 min). Details in `CLAUDE_LOG.md`.
- **Follow-ups:** weak "Explain" assertion and fixed sleeps in the completion tests (non-blocking, see log); UI tests in regular CI remain SUM-011.

### SUM-002 · Measure test coverage
- **Owner:** Codex · **Reviewer:** Claude · **Depends on:** —
- **Description:** Run unit tests with `-enableCodeCoverage YES`; report line coverage for `Sumline/Core` and overall via `xcrun xccov`.
- **Acceptance:** Numbers recorded in `CODEX_LOG.md` and STATUS; no invented figures.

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

### SUM-011 … SUM-017
Backlog; specs will be written when their milestone starts (see ROADMAP).
