# Task registry

Owned and consolidated by Claude. Codex reports progress in `CODEX_LOG.md`; Claude updates this file. One editor at a time.

Statuses: BACKLOG · READY · IN_PROGRESS · BLOCKED · IN_REVIEW · CHANGES_REQUESTED · DONE.
Priorities: P0 (blocks release or loses data) · P1 (this milestone) · P2 (soon) · P3 (later).

The maintainer approved the development phase on 2026-11-24. READY tasks can start once their owner claims them in their log.

## Summary

SUM-003…006 are merged into `main` (CI fix in PR #1; warnings, parser depth and golden tests with the Colonna redesign merge `a782dd7`). SUM-007…012, 015, 016 and SUM-032…038 are merged into `main` and pushed on 2026-12-18 (`3332946`).

| ID | Title | Owner | Prio | Status | Milestone |
|---|---|---|---|---|---|
| SUM-000 | Agent documentation initialization | Claude | P1 | DONE | M1 |
| SUM-001 | Run UI tests and record results | Claude | P1 | DONE | M1 |
| SUM-002 | Measure test coverage | Codex | P2 | DONE | M1 |
| SUM-003 | Verify CI on GitHub with Xcode 27 | Codex | P1 | DONE | M1/M4 |
| SUM-004 | Fix Swift concurrency warnings | Codex | P1 | DONE | M2 |
| SUM-005 | Confirm and guard parser nesting depth | Codex | P1 | DONE | M2 |
| SUM-006 | Golden tests for Syntax.md and PRD examples | Codex | P1 | DONE | M2 |
| SUM-007 | Remove Italian UI string | Claude | P2 | DONE | M2 |
| SUM-008 | Replace dead "Input rapido" UI assertion; rename `numa-` temp file | Claude | P3 | DONE | M2 |
| SUM-009 | Review open questions of the "high value" plan against code | Claude | P2 | DONE | M1 |
| SUM-010 | Manual UX and accessibility walkthrough | Claude | P1 | IN_REVIEW | M1/M3 |
| SUM-011 | UI tests in CI | Claude | P2 | IN_REVIEW | M4 |
| SUM-012 | Issue and pull request templates | Claude | P2 | DONE | M4 |
| SUM-013 | Secret scanning and push protection | Maintainer | P2 | BACKLOG | M4 |
| SUM-014 | README screenshots (light and dark) | Maintainer | P1 | BACKLOG | M4 |
| SUM-015 | Reproducible release build from a clean clone | Claude | P1 | DONE | M5 |
| SUM-016 | Versioning, tag and release notes plan | Claude | P1 | DONE | M5 |
| SUM-017 | Announcement drafts and issue-triage process | Claude | P2 | BACKLOG | M6 |
| SUM-018 | Final security and UX review before release | Claude | P1 | BACKLOG | M5 |
| SUM-019 | Real-world testing on a clean Mac account | Maintainer | P1 | BACKLOG | M5 |
| SUM-020 | Public release approval and publication | Maintainer | P0 | BACKLOG | M5 |
| SUM-021 | Publish announcement and engage with early community | Maintainer | P2 | BACKLOG | M6 |
| SUM-022 | Fix confirmed user-reported bugs with regression tests | Codex | P2 | BACKLOG | M6 |
| SUM-023 | Long-term roadmap proposal | Claude | P3 | BACKLOG | M6 |
| SUM-030 | Decide and implement error-bar text scaling | Claude/Codex | P3 | BACKLOG | M3 |
| SUM-031 | Differentiation review versus Numi | Claude | P2 | BACKLOG | M3 |
| SUM-032 | Fix confirmed accessibility findings A-010, A-011 | Claude/Codex | P2 | DONE | M3 |
| SUM-033 | Light-theme contrast audit failures in CI | Claude | P0 | DONE | M4 |
| SUM-034 | Re-check pre-redesign audit entries | Claude | P2 | DONE | M3 |
| SUM-035 | Replace deprecated `Text + Text` | Claude | P3 | DONE | M2 |
| SUM-036 | Redesign leftovers (Fix chip, editor lock, Show which, editor menu, DESIGN_SYSTEM.md) | Claude | P1 | DONE | M2 |
| SUM-037 | Sync the String Catalog with the redesign | Claude | P2 | DONE | M2 |
| SUM-038 | Copy Diagnostic Info in Settings | Claude | P2 | DONE | M3 |
| SUM-042 | Remove unused icon-name keys and add readable symbol names to the String Catalog | Claude | P3 | DONE | M2 |
| SUM-039 | "Fix This Line" and "SumTools…" editor menu items (board S2 · A) | Claude | P3 | DONE | M2 |
| SUM-040 | Unify the two fix entry points (Fix chip vs error bar sheet) | Claude | P3 | DONE | M2 |
| SUM-041 | Fix chip anchoring versus board S2 · A | Claude | P3 | DONE | M2 |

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
- **2026-11-24 (Claude):** Both runs ever made failed before any step: no hosted macOS runner acquired the job (runs 41863120319, 45420757981). Blocked on a maintainer decision about the runner (see AUDIT A-003).
- **2026-12-02 (Claude):** PR run 46916719435 with `runs-on: xcode-27` succeeded (unit tests 1 min 36 s). Acceptance met; waiting for merge. Tutti status left to Codex/maintainer.
- **2026-12-02 (Claude) · still BLOCKED, proposal ready:** No new runs since 2026-11-24 (public API: 2 runs, both failed before any step). `gh` token invalid, so only the public API was readable. `actions/runner-images` README now lists an Xcode 27 arm64 image with labels `xcode-27` / `xcode-27-xlarge` (macOS 27.0.1, Xcode 27 GA announced). `macos-latest` still maps to macOS 26, so the current `ci.yml` would not build even with capacity. Proposed change: `runs-on: xcode-27` and drop the `xcode-select` step (Xcode 27 is the image's Xcode). To verify: push a `codex/sum-003-ci-xcode-27` branch and watch the run; needs maintainer approval to push. Unknown: whether `xcode-27` is free for this repo/plan and whether capacity is better than `macos-latest`.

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
- **2026-12-18 (Claude) · DONE:** Re-check (SUM-034) found both already resolved by the redesign: gallery fields labelled (`Templates/TemplateGalleryView.swift:70`, `:226`); light accent `#556004` measures 6.86:1 on the canvas. See AUDIT.md "Re-check 2026-12-17".

### SUM-033 · Light-theme contrast audit failures in CI
- **Owner:** Claude · **Reviewer:** Maintainer · **Status:** DONE
- **Description:** Run 50142927890 failed 14 `SumlineScreenshotTests` with "Contrast failed" on small grey captions in light mode. Locally (2x) all 30 pass with `-appearance light`.
- **Cause (Confirmed):** the hosted runner screen is 1x (1024×768 px artifact screenshots); anti-aliasing lightens small text below the audit threshold. Backgrounds are opaque and the text uses `inkSecondary`/`inkTertiary` tokens directly.
- **Fix (approved by the maintainer):** `audit()` excludes `.contrast` when `backingScaleFactor < 2`; `AppearanceTests` still measures every token pair. Commit `7793d85`. Trade-off: contrast is not audited on non-Retina screens.

### SUM-034 · Re-check pre-redesign audit entries
- **Owner:** Claude · **Status:** DONE · commit `5c4774b`
- **Result:** A-001, A-010, A-011, A-013 resolved with evidence; A-012 stays Suspected until a VoiceOver check (part of SUM-010); resolved on 2026-12-18 from the live accessibility tree (see AUDIT.md).

### SUM-035 · Replace deprecated `Text + Text`
- **Owner:** Claude · **Status:** DONE · commit `941c3da`
- **Result:** two lines in `CalculatorDocumentView.swift` use `Text` interpolation; build has 0 warnings. Visual check by isolated `ImageRenderer` renders (byte-identical), not by an app screenshot.

### SUM-036 · Redesign leftovers
- **Owner:** Claude · **Status:** DONE · commits `012ef13`, `3332946`
- **Result:** Fix chip on the active error line; editor locked while SumTools works (Esc stops it); "Show which" marks the lines whose result would change and the message gives the count; editor context menu adds Writing Tools and Services (submenus capped at 340 pt after a crash with a long Services menu); DESIGN_SYSTEM.md rewritten from `SumlineAppearance.swift`.
- **Open:** none (SUM-039, SUM-040, SUM-041 done on 2026-12-18).

### SUM-037 · Sync the String Catalog with the redesign
- **Owner:** Claude · **Status:** DONE · commit `2563cac`
- **Result:** 105 keys added, 15 removed after a repository-wide grep for each.

### SUM-038 · Copy Diagnostic Info in Settings
- **Owner:** Claude · **Status:** DONE · commit `bbae3e4`
- **Result:** General › Diagnostics copies app and macOS version, AI status, ECB reference date of the rates and note count; never note text. Placement and rates date confirmed by the maintainer.

### SUM-039 · "Fix This Line" and "SumTools…" editor menu items
- **Owner:** Claude · **Status:** BACKLOG
- **Owner:** Claude · **Status:** DONE · commit `cdfe4a1` (branch `claude/sum-039-041-fix-entry-points`)
- **Decision (maintainer, 2026-12-18):** both items as on board S2 · A. "SumTools…" opens the panel, as ⌘J does (`openSumTools`). "Fix This Line" is the chip's action, shown only when the line under the pointer is an error of its own and SumTools is idle.
- **Result:** the editor menu starts with Fix This Line (⌘↩) and SumTools… (⌘J), a separator, then the existing items (`GhostTextEditor.swift`, `PredictiveTextView.menu(for:)`). The line is the one under the pointer, not the caret. Strings: "Fix This Line" added; "SumTools…" already existed.
- **Verified:** build, unit 187/187, 0 new warnings. `testEditorMenuOffersFixThisLineOnlyOnAnErrorLine` written but **not run**: UI tests cannot start while the maintainer is away (Automation Mode needs authentication; screen locked). CI will run it after the push.

### SUM-040 · Unify the two fix entry points
- **Owner:** Claude · **Status:** BACKLOG
- **Owner:** Claude · **Status:** DONE · commit `cdfe4a1`
- **Decision (maintainer, 2026-12-18):** the chip's behavior wins. The error bar's "Fix with SumTools" calls the chip's `onFixLine(caretLine)`: that line alone, straight into review, the "Suggested Fix" sheet only when neither rules nor the model find a fix, the panel's error card if the job fails. The button shows only where the chip would (a root error line, no proposal under review) and dims while SumTools works; one predicate (`isFixable`/`canFix`) serves chip, bar and menu.
- **Result:** `testFixWithSumToolsOnlyFollowsTheActiveError` now expects the review (`applyProposal`) instead of the sheet. Nothing became dead code: `correct` is still the fallback.
- **Left as is (flag):** the error message in the results column (`correct-<line>`, tooltip "Click to suggest a fix") still opens the "Suggested Fix" sheet directly: a third door with the older behavior. Not part of the brief; one line in `ResultLineView`/`CalculatorDocumentView` to unify if wanted.

### SUM-041 · Fix chip anchoring
- **Owner:** Claude · **Status:** BACKLOG
- **Owner:** Claude · **Status:** DONE · commit `7c67f48`
- **Board spec (S2 · A):** the chip is `position:absolute; right:150px; top:3px` in the error row, which sits 6 px inside a 640 px window: its right edge is 156 pt from the window's right edge, whatever the message says.
- **Decision:** keep that 156 pt anchor from the editor row's right edge; move the chip left, never right, only when the message and its icon plus 12 pt would reach it, or when it would enter the results column (`fixChipDistance`, documented in `DESIGN_SYSTEM.md`).
- **Evidence:** snapshots of the document view rendered offscreen at 640 pt (screen locked, so no app-window screenshot): with a short message the chip's right edge is 156 pt from the right edge, to the pixel of the board's render (`confronto/SUM-041-anchor-app-over-board.png`: app row above, board row below). The anchor proof used a temporarily emptied message, because the app's own messages ("Unknown variable: x", 143 pt at 12.75 pt with the icon) are wider than the board's 11 px "unknown unit “euro”" (104 pt): with them the chip sits 173 pt from the edge, 12 pt clear of the message. Also checked at 420 and 900 pt and with a truncated message (chip stops 12 pt before the column). Chip size matches the board within 1 pt.
- **Not verified:** the same position in the real window (toolbar, sidebar, inspector); light mode.

### SUM-042 · String Catalog icon-name cleanup
- **Owner:** Claude · **Status:** DONE · commit `4756e84`
- **Result:** 13 capitalized icon-name keys removed (no literal use anywhere; last use dropped in `13c3d22`); 60 lowercase SF Symbol keys used by `LocalizedStringKey(symbol)` in `SidebarAppearanceEditor.swift:249` added with readable English values, so tooltips and VoiceOver no longer read raw symbol names. Unit 187/187. Names such as "Tools", "Dining", "Coffee", "Pet", "Music", "Sports", "Running" are interpretations of the symbol names.
