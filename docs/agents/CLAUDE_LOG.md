# Claude log

Owned by Claude: audits, architectural decisions, review findings, documentation changes and recommendations. Newest entry first.

## 2026-12-18 · SUM-039/040/041 · Fix entry points, editor menu, chip anchor · A-012
- **Branch / commits:** `claude/sum-039-041-fix-entry-points`: `cdfe4a1` (SUM-040, SUM-039), `7c67f48` (SUM-041), then the docs commit.
- **Changed:** the error bar's button calls the Fix chip's action; the editor menu gains Fix This Line and SumTools…; the chip is anchored at the board's 156 pt offset and yields to long messages and the results column. DESIGN_SYSTEM.md, Changelog, TASKS, AUDIT updated.
- **Verified:** unit 187/187, 0 new warnings, UI test target builds. Chip position by offscreen renders of the document view against a render of board S2 · A (Chrome headless). A-012 by walking the accessibility nodes in-process (verdict in AUDIT.md).
- **Not verified:** UI tests (Automation Mode needs the maintainer; the screen was locked), so the new and the changed UI test have never run; the menu on screen; the chip in the real window and in light mode; spoken VoiceOver.
- **Open:** the results-column error message still opens the "Suggested Fix" sheet (see SUM-040).

## 2026-12-17/18 · SUM-033…038 · Remaining work after the redesign
- **Branches and commits:** one branch per task from `main` `0a9cee9`: SUM-033 `7793d85`, SUM-034 `5c4774b`, SUM-035 `941c3da`, SUM-036 `012ef13` + `3332946`, SUM-037 `2563cac`, SUM-038 `bbae3e4`. Merged by the maintainer into `main` (`490672e`, then fast-forward to `3332946`) and pushed on 2026-12-18 with approval.
- **SUM-033 (CI contrast):** all 30 `SumlineScreenshotTests` pass locally in light mode; the CI artifact shows a 1x runner (1024×768 px). Maintainer approved skipping `.contrast` on 1x screens. CI run 50255645085 on `3332946` confirmed it: all 30 screenshot tests passed on the runner (2125 s). The same run failed `testEditorMenuHasWritingToolsAndServices` (SUM-036): the test skips when `CI` is set, but GitHub's `CI` is not forwarded to the XCUITest runner. Fix: `TEST_RUNNER_CI: "true"` on the UI test step, since xcodebuild forwards `TEST_RUNNER_`-prefixed variables without the prefix.
- **Tests:** unit 187/187 (13 suites, 2 known issues); full UI suite 63 run, 62 passed, 1 skipped, 0 failed (local, `3332946`). The first UI run after the rebase stopped with the screen locked; a later run failed to start because Automation Mode needs user authentication, then passed with the maintainer present.
- **Process notes:** two agents running screenshot tests on one Mac interfere (second Sumline window, timeouts): run UI suites one at a time. `xcodebuild` needs the sandbox disabled here (CoreSimulator, derived data).
- **SUM-042 (2026-12-18):** catalog icon-key cleanup, commit `4756e84`, unit 187/187.
- **Open:** SUM-039…041 (design decisions), A-012 VoiceOver check.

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

## 2026-12-02 · SUM-010 · Accessibility walkthrough (automated part)
- **Branch / commit:** `claude/sum-010-a11y-walkthrough`, stacked on SUM-011. Docs only.
- **Method:** a temporary UI test (not committed: it has no assertions, it only records) ran `performAccessibilityAudit(for: .all)` and took window-only screenshots in light (`-appearance light`), dark, 24 pt (`-fontSize 24`) and with a 120-line note pasted via the pasteboard (restored afterwards), plus the template gallery. Contrast ratios computed from `SumlineAppearance` hex values. Reduce Motion and Increase Contrast read in code; system settings were not changed.
- **Results:** see AUDIT A-004 update. Contrast audit clean; long note fine (1.6 s); new A-010, A-011 (Confirmed → Tutti task SUM-032), A-012, A-013 (Suspected).
- **Evidence:** 5 screenshots published to the Tutti project; local copies and the walkthrough test in `build/sum010-shots/` (ignored).
- **Left for the maintainer:** the 4-step manual checklist in A-004.

## 2026-12-02 · SUM-011 · UI tests in CI (and full UI run for the stack)
- **Full UI run:** `xcodebuild … -only-testing:SumlineUITests test` on `714e742` (tip of the stack, includes SUM-007/008) → 13/13 passed in 97.4 s, `** TEST SUCCEEDED **`. Confirms the renamed `testLaunchShowsCalculationWorkspace` (SUM-008).
- **CI state:** public API shows PR run 46916719435 (2026-12-02, `codex/sum-003-ci-xcode-27`, `runs-on: xcode-27`) succeeded; unit tests step 1 min 36 s. First CI run ever that executed. A-003, STATUS and SUM-003 notes updated.
- **What changed:** `.github/workflows/ci.yml` adds `UI tests` (same command as above, with `-resultBundlePath`) and uploads the xcresult on failure. Branch `claude/sum-011-ui-tests-ci`, stacked on SUM-016. YAML parses.
- **Not verified:** whether hosted runners allow XCUITest (Accessibility/TCC) and whether the 2–3 s waits hold there. The workflow only runs on pull requests and on `main`, so checking needs a push and a PR — waiting for maintainer approval.

## 2026-12-02 · SUM-016 · Versioning, tag and release-notes plan
- **Branch / commit:** `claude/sum-016-release-plan`, stacked on SUM-015. Docs and one script comment.
- **What changed:** new `docs/RELEASE_PLAN.md` (SemVer tags, version/build rules, release steps, notes template with install steps, wording limits). Replaced "right-click › Open" in `scripts/release.sh`, DECISIONS D-017, ROADMAP and SUM-015's acceptance: Apple removed that Gatekeeper override in macOS 15 (https://developer.apple.com/news/?id=saqachfa).
- **Decision for the maintainer:** first public version `0.1.0` (recommended) or `1.0.0`.
- **Not verified:** the exact Gatekeeper dialog on macOS 27 (check in SUM-019). `bash -n scripts/release.sh` passes.

## 2026-12-02 · SUM-015 · Release build from a clean clone
- **Branch / commit:** `claude/sum-015-release-build`, stacked on SUM-012. Reassigned from Codex by the maintainer.
- **Run:** `git clone` of `f72d79b` into a temp directory, then `scripts/release.sh` without `DEVELOPER_ID` → `dist/Sumline-1.0.zip` (2.8 MB) in 18 s; 0 compiler warnings; `codesign --verify --deep --strict` OK; signature ad-hoc, arm64, `LSMinimumSystemVersion` 27.0, version 1.0 (1). Bundle contains the binary, icon, assets, `BuiltInTemplates.json` and `PrivacyInfo.xcprivacy`, nothing else.
- **Finding A-009 (Confirmed, fixed):** the zip carried `._*` AppleDouble entries from `com.apple.provenance`; extracting with `unzip` made `codesign` fail. `ditto` now runs with `--norsrc --noextattr` in both zip steps. Re-run from a clean clone: no `._` entries; `ditto -x -k` and `unzip` extractions both verify.
- **Not verified:** launching the app (it would open on the maintainer's screen), the Developer ID / notarization path (no certificate, D-017), a tagged build and a clean-account install (SUM-016, SUM-019).

## 2026-12-02 · SUM-012 · Issue and pull request templates
- **Branch / commit:** `claude/sum-012-github-templates`, stacked on SUM-009. Reassigned from Codex by the maintainer.
- **What changed:** `.github/ISSUE_TEMPLATE/bug_report.md`, `feature_request.md`, `config.yml` (points security reports to the repository's security policy), `.github/pull_request_template.md` (checklist mirrors CONTRIBUTING and the Definition of Done); CONTRIBUTING.md links all three. The bug template asks reporters to remove private content from note lines.
- **Tests:** front matter and `config.yml` parse as YAML; every link in CONTRIBUTING.md resolves. No source changed.
- **Not verified:** how GitHub renders the templates and whether the `bug` / `enhancement` labels exist (GitHub defaults); visible only after a push.

## 2026-12-02 · SUM-009 · Close the "high value" plan
- **Branch / commit:** `claude/sum-009-high-value-plan`, stacked on SUM-008. Docs only.
- **Source:** the original plan is not in the repository (private planning repo); the four open questions listed in TASKS.md were answered from code, tests, `docs/Syntax.md` and commit `7d98bd0`.
- **Result:** D-019 in DECISIONS.md. Every behavior already has a unit test and a Syntax.md paragraph; no gap found. The 13 built-in templates are tested by `builtInsEvaluate`.
- **Tests:** covered by the SUM-008 run on the same code (136 passed, 0 warnings); no source changed.
- **Raised to the maintainer:** should plain text lines appear as empty-result table rows in the Markdown export?

## 2026-12-02 · SUM-008 · Test hygiene
- **Branch / commit:** `claude/sum-008-test-hygiene`, stacked on `claude/sum-007-italian-string`. Committed under the maintainer's 2026-12-02 authorization.
- **What changed:** `SumlineUITests.swift`: removed `XCTAssertFalse(app.textFields["Input rapido"].exists)`, which could never fail (no element ever had that name), and renamed the test `testLaunchShowsCalculationWorkspace`. `SumlineTests.swift`: temp file `numa-unreadable-…` → `sumline-unreadable-…`. A-005 and A-006 status updated.
- **Why remove instead of replace:** a failable replacement ("no text field in the window at launch") could trip on the sidebar's `.searchable` field and cannot be checked without running UI tests. The command bar removal is better covered by `testContextualActionsReplaceTheRemovedCommandBar`.
- **Tests:** `build-for-testing` (app, unit and UI targets) succeeded; `-only-testing:SumlineTests test` → 136 passed (2 known issues from SUM-006), 0 compiler warnings. `grep numa\|Input rapido` over sources and tests: no matches.
- **Not verified:** UI tests not run (the maintainer is using the Mac). Run them before merging.
- **Next:** maintainer review; full UI run when the Mac is free.

## 2026-12-02 · SUM-007 · Remove Italian UI string
- **Branch / commit:** `claude/sum-007-italian-string` worktree `../Sumline-SUM-007`, rebased onto `codex/sum-004-concurrency-warnings` at `9c9152d` (SUM-004…006 not in `main` yet; merge that branch first). Committed under the maintainer's 2026-12-02 authorization to commit verified tasks. Task reassigned from Codex to Claude by the maintainer.
- **What changed:** `UI/CalculatorWorkspaceView.swift:412` fallback message is now `String(localized: "No calculation result is available.")`; key added to `Localizable.xcstrings`. A-005 status updated in `docs/AUDIT.md`.
- **Tests:** `xcodebuild … -only-testing:SumlineTests test` with ad-hoc signing → 136 passed (2 known issues are SUM-006's documented gaps), 0 compiler warnings on the rebased branch. The key is extracted into `CalculatorWorkspaceView.stringsdata`. `grep` for Italian words in `Sumline/`: no matches; the only remaining hit is `"Input rapido"` in `SumlineUITests.swift:19` (SUM-008).
- **Finding:** engine error messages are confirmed not in the String Catalog; deliberately unchanged (see A-005 status).
- **Not verified:** UI tests not run; the fallback is unreachable today (`CalculatorEngine.evaluate` maps `components(separatedBy: .newlines)`, which always has at least one element), so the message cannot be checked on screen. Kept as a defensive fallback, as the task asked, instead of a force unwrap.
- **Next:** independent review (Codex is away; maintainer), then merge with maintainer approval.

## 2026-11-24 · SUM-000 · Agent documentation initialization
- **Branch / commit:** branch `docs/agent-setup` from `main` at `c5016cf`; approved by the maintainer and committed on 2026-11-24.
- **What changed:** Added `AGENTS.md`, `CLAUDE.md`, `CONTRIBUTING.md`, `SECURITY.md`, `CHANGELOG.md`, `docs/PROJECT_CONTEXT.md`, `docs/ARCHITECTURE.md`, `docs/DESIGN_SYSTEM.md`, `docs/DECISIONS.md`, `docs/ROADMAP.md`, `docs/STATUS.md`, `docs/AUDIT.md`, `docs/agents/*`. Updated the README feature list and links. No source code changed.
- **Tests:** `xcodebuild … -only-testing:SumlineTests test` with ad-hoc signing → 119 passed, 10 concurrency warnings. UI tests not run.
- **Sources used:** repository, Git history, the maintainer's private planning repository (PRD, plans, UI audit), Codex and Claude global instructions. Previous chat conversations were not available.
- **Not verified:** UI tests, coverage, GitHub CI state, manual accessibility, full code review.
- **Recommendations:** start with SUM-004/005 (Codex) and SUM-010/009 (Claude); keep the 5 unpushed commits and any push behind maintainer approval.
- **Next:** development phase approved; merge of `docs/agent-setup` into `main` still needs the maintainer.

## 2026-11-24 · SUM-001 · Full test suite (unit + UI) run and recorded
- **Commit / branch:** `main` at `d456fb4` (working tree with uncommitted docs changes only; no source modified).
- **Command:** `xcodebuild -project Sumline.xcodeproj -scheme Sumline -destination 'platform=macOS' -derivedDataPath /tmp/sumline-dd-sum001 -resultBundlePath /tmp/sumline-sum001.xcresult test CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=` (no `-only-testing`).
- **Environment:** MacBook Pro, Apple silicon (arm64), macOS 27.2.1 (26B131), Xcode 27.0 (27A266a). Run at 18:56–18:58 local time with the Mac otherwise idle.
- **Result:** `** TEST SUCCEEDED **`. 132 tests, **0 failures, 0 skipped, 0 expected failures**. Parameterized Swift Testing cases expand to 329 test runs (29 tests with dynamic parameters → 226 runs). Unit suite `SumlineTests`: 119 tests, all passed. UI suite `SumlineUITests`: 13 tests, all passed in 98.2 s.
- **UI tests (all passed):** testLaunchShowsCalculationWorkspaceWithoutCommandBar 3.3 s · testClipboardKeyboardActionUpdatesOpenEditor 4.4 s · testClickingResultCopiesValueWithUnit 7.2 s · testCompletionListStaysClosedWhenSwitchedOff 6.2 s · testCompletionListAcceptsTheChosenNameWithTab 6.5 s · testCopyLineResultShortcutCopiesCurrentResult 6.5 s · testEscapeClosesTheListAndKeepsWhatWasTyped 6.7 s · testReturnWithNothingChosenOnlyClosesTheList 6.8 s · testCompletionListChoosesAnotherNameWithArrows 6.9 s · testCalculationUpdatesResultAndNewNoteClearsEditor 9.0 s · testSidebarCanOpenSearchAndClose 9.2 s · testContextualActionsReplaceTheRemovedCommandBar 10.9 s · testGalleryCreatesNoteFromTemplate 14.8 s.
- **Warnings:** the same **10** main-actor isolation warnings as the baseline, all in `Sumline/UI/SumlineSettings.swift` (9, lines 46–59) and `Sumline/UI/WaveSampleView.swift:34` (1). Confirms AUDIT A-001 is unchanged; no new warnings from the UI-test targets.
- **Runtime warnings (new observation, non-blocking):** the result bundle records 9 priority-inversion runtime warnings ("Thread running at User-interactive QoS waiting on a lower QoS thread"), all flagged `[Internal]` by Xcode. Not reproduced in app code and not attributed to a Sumline symbol; noted here rather than filed as a task.
- **Failures turned into tasks:** none — nothing failed.
- **Notes:** the UI tests honor `SUMLINE_UI_TESTING=1` (offline, temporary notes file); the real notes file was not touched. No network request was made. Derived data and the result bundle were written outside the repository (`/tmp`).


## 2026-11-24 · PM coordination · Tutti Task Board initialization
- **What changed:** Populated the Tutti Task Board (Room `384b6165-c553-498d-865e-c37cc5b499d6`, Project "SumLine" `b406b3a4-c02a-4de8-826e-8199f2ec7a0c`) from the existing docs (AGENTS.md, CLAUDE.md, PROJECT_CONTEXT.md, ROADMAP.md, STATUS.md, AUDIT.md, DECISIONS.md, TASKS.md, CODEX_LOG.md, CLAUDE_LOG.md) and repository/Git state. Created 13 category labels (Engineering, Architecture, Security, Bug, Testing, Performance, UI/UX, Accessibility, Documentation, CI/CD, Release, Community, Review) plus 6 milestone labels (M1–M6). Created 26 task cards: SUM-000 (closed, already done) and SUM-001 through SUM-023, plus two new M3 tasks (SUM-030 error-bar scaling, SUM-031 differentiation review) surfaced from AUDIT A-007 and the roadmap that had no prior ID. Added 5 new M5/M6 IDs (SUM-018…SUM-023) for roadmap items that existed only as prose ("final security/UX review", "real-world testing", "release approval", "community engagement", "long-term roadmap") so every actionable item now has a card and an ID.
- **Limitation found:** Tutti Tasks cannot have an Agent as the native assignee ("Agents execute Tasks through Sessions and cannot be assignees") — only the human Room member (Ariele Fumagalli) can be set there. Codex/Claude ownership is therefore recorded in each card's description ("Assigned agent: …") rather than the native assignee field; the native assignee was used only for the Maintainer-owned cards (SUM-013, SUM-014, SUM-019, SUM-020, SUM-021). Native "done" status could not be set by this agent session (task status only accepts todo/in_progress/in_review/blocked); SUM-000 was marked via `task close` instead, since it is already complete and approved.
- **Not changed:** No application source code touched; no task implementation started; no commits made (docs/agents/TASKS.md updated in the working tree only, not committed).
- **Next:** docs/agents/TASKS.md Summary table and per-task details synchronized with the board; maintainer should decide whether/when to commit this docs update.

## 2026-11-24 · SUM-003 · CI analysis
- **Commit:** `main` at `d456fb4`, pushed with maintainer approval.
- **Finding:** CI has never executed. Runs 41863120319 (2026-11-04) and 45420757981 (2026-11-24) both ended after ~15 minutes with "The job was not acquired by Runner of type hosted even after multiple attempts" and macOS arm64 capacity warnings. No checkout, build or test step ran.
- **Changed:** AUDIT A-003, STATUS (baseline, CI, blockers), TASKS SUM-003 → BLOCKED.
- **Not verified:** whether any hosted image has Xcode 27.
- **Next:** maintainer chooses: re-run later, pin another hosted image, or a self-hosted runner restricted from fork pull requests.
