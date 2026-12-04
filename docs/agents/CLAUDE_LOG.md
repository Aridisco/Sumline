# Claude log

Owned by Claude: audits, architectural decisions, review findings, documentation changes and recommendations. Newest entry first.

## 2026-12-04 · SUM-009 · "High value" plan questions
- **Branch:** `claude/sum-009-high-value-plan` from `main` at `4d608b8`. Docs only.
- **What changed:** D-019 in `DECISIONS.md` answers the four open questions from code and tests; A-009 added to `AUDIT.md`.
- **Evidence:** `CalculatorEngine.swift`, `NoteExport.swift`, `UserFunction.swift`, `Tokenizer.swift`; tests `totalWithoutSubtotals`, `markdown`, `noteFunctions`, `noteFunctionWinsOverGlobal`, `libraryIgnoresReserved`, `builtInsEvaluate` (green in CI on `main`).
- **Not verified:** the original plan text, which lives outside this repository; the questions are the ones listed in SUM-009.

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
