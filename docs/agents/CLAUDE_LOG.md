# Claude log

Owned by Claude: audits, architectural decisions, review findings, documentation changes and recommendations. Newest entry first.

## 2026-12-04 · SUM-001 · First UI test run
- **Where:** temporary workflow `.github/workflows/ui-tests.yml` on branch `claude/project-thread-m0kpjq` (commit `06d3986`, based on PR #1), runner `xcode-27`. The branch was then reset to `main` for this docs commit; the workflow is not on `main`.
- **Result:** run 47397686675, attempt 2: 13/13 UI tests passed in 161 s (macOS 27.0.1, Xcode 27.1, ad-hoc signing). Slowest: `testCalculationUpdatesResultAndNewNoteClearsEditor` 22.1 s, `testGalleryCreatesNoteFromTemplate` 21.1 s; others 6.8–14.8 s. Attempt 1 was cancelled after 15 min: "The job was not acquired by Runner of type hosted".
- **Warnings:** the same 10 Swift concurrency warnings as SUM-004; an XCTest priority-inversion warning in 9 tests (non-blocking).
- **Findings (non-blocking, read in code):**
  - `SumlineUITests/SumlineUITests.swift:157`: `descendants(matching: .any)["Explain"]` also matches the Clipboard menu item "Explain" (`Sumline/SumlineApp.swift:45`), so it does not prove the context menu opened. Fix: query the context menu's items, or rely on the `Copy Result` assertion.
  - Completion tests use `Thread.sleep(1)`/`0.5` and 2–3 s timeouts; one green run does not show they are stable on slower runners.
  - Four tests clear or set `NSPasteboard.general`: running the suite on a personal Mac overwrites its clipboard.
- **Next:** SUM-011 (UI tests in regular CI) can reuse the workflow step.

## 2026-12-04 · Status docs refresh and SUM-003 review
- **Branch:** `claude/project-thread-3dii1g` from `main` at `d456fb4`. Docs only.
- **What changed:** `STATUS.md`, `TASKS.md`, `AUDIT.md` (A-003) and `PROJECT_CONTEXT.md` aligned with the real state: `main` at `d456fb4` is pushed, `docs/agent-setup` is merged, CI on `main` is cancelled for lack of a `macos-latest` runner, PR #1 fixes it with `runs-on: xcode-27`.
- **Evidence:** `git log origin/main`, GitHub Actions runs 41863120319 and 45420757981 (cancelled), 46916719435 (PR #1, success, Xcode 27.1, 119 tests).
- **Review SUM-003:** two-line workflow change, correct; no blocking findings. Codex has not logged the task.
- **PR #1:** merged on 2026-12-04 with the maintainer's approval (`730374f`); first `main` run on `xcode-27` green. SUM-003 DONE.
- **Next:** SUM-004 (warnings, still 10 in CI) and SUM-005.

## 2026-11-24 · SUM-000 · Agent documentation initialization
- **Branch / commit:** branch `docs/agent-setup` from `main` at `c5016cf`; approved by the maintainer and committed on 2026-11-24.
- **What changed:** Added `AGENTS.md`, `CLAUDE.md`, `CONTRIBUTING.md`, `SECURITY.md`, `CHANGELOG.md`, `docs/PROJECT_CONTEXT.md`, `docs/ARCHITECTURE.md`, `docs/DESIGN_SYSTEM.md`, `docs/DECISIONS.md`, `docs/ROADMAP.md`, `docs/STATUS.md`, `docs/AUDIT.md`, `docs/agents/*`. Updated the README feature list and links. No source code changed.
- **Tests:** `xcodebuild … -only-testing:SumlineTests test` with ad-hoc signing → 119 passed, 10 concurrency warnings. UI tests not run.
- **Sources used:** repository, Git history, the maintainer's private planning repository (PRD, plans, UI audit), Codex and Claude global instructions. Previous chat conversations were not available.
- **Not verified:** UI tests, coverage, GitHub CI state, manual accessibility, full code review.
- **Recommendations:** start with SUM-004/005 (Codex) and SUM-010/009 (Claude); keep the 5 unpushed commits and any push behind maintainer approval.
- **Next:** development phase approved; merge of `docs/agent-setup` into `main` still needs the maintainer.
