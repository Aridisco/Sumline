# Codex log

Owned by Codex: implementation progress, completed tasks, tests, commits, blockers and pending reviews. Newest entry first. Format in [HANDOFF.md](HANDOFF.md).

## 2026-12-11 · Index note titles and tags in Spotlight

- Successful loads and saves update a private on-device Core Spotlight index. The index removes deleted IDs, and a Spotlight activity opens the note by its stable UUID.
- The unit suite passed with 167 cases and two existing expected issues in `/tmp/sumline-notes-spotlight-unit.xcresult`. The test verifies metadata and activity routing without touching the live index. Opening a result via macOS Spotlight remains a manual check.

## 2026-12-11 · Organize notes in the sidebar

- The notes archive now stores folders and pinned notes. Legacy arrays decode without being rewritten until the next save. A failed recovery move blocks saves for the session, protecting the original archive.
- The sidebar can create, rename and remove folders, move notes, pin them above the folder sections, and filter by existing tags. Removing a folder preserves its notes. The migration and recovery ran only on temporary data.
- The unit suite passed with 166 tests and two existing expected issues. The focused folder, pin and tag scenario and the sidebar accessibility audit both passed. Bundles: `/tmp/sumline-notes-data-unit-final.xcresult` and `/tmp/sumline-notes-data-ui3.xcresult`.

## 2026-12-11 · SUM-009 · Complete the high-value plan with a note receipt

- Both PDF commands open the same R07 preview. The engine's formatted results are captured once for the preview, plain-text copy, and paginated PDF. Printing still uses the full note.
- The standalone unit run passed with 165 tests and two existing expected issues. The focused UI test covered both menu routes, the clipboard, the native save panel and the 24 pt accessibility audit. The complete scheme passed with 165 unit tests and 55 UI tests, two existing expected issues and no skips. Bundle: `/tmp/sumline-high-value-full.xcresult`.
- Existing subtotal, result copy, user functions and all 13 built-in templates were verified by the suite. System accessibility checks remain in the private handoff.

## 2026-12-11 · SUM-032 · Recheck the November fixes on Colonna

- The notes toolbar tooltip appeared on hover and dismissed when the sidebar opened. An isolated 110-line note at 24 pt kept results aligned across wrapped lines and scrolling. The active error bar showed the complete dependency diagnostic.
- Clicking an error opened a local correction for review. Replace Line changed only that line. A second case with no valid suggestion showed the engine diagnostic and Close.
- Bundles: `/tmp/sumline-fix-audit.xcresult` (tooltip and correction passed) and `/tmp/sumline-fix-long-note.xcresult` (long note passed after querying the diagnostic's accessibility value). The complete scheme on the same app source passed in `/tmp/sumline-colonna-p6-b3-complete.xcresult`. The shipped changes here are documentation for compound rates and the current design.

## 2026-12-11 · SUM-033 · Rotate empty-note calculation examples

- Each newly selected empty note advances a four-example rotation. The prompt stays stable while editing the same note and is exposed as AppKit accessibility help while the editor is empty.
- On the built-in display, the General preview passed all three screenshot cases. The full macOS scheme passed with 164 unit tests, 54 UI tests, two existing expected issues and no skips. Bundle: `/tmp/sumline-colonna-p6-b3-complete.xcresult`.
- The existing proposal test passed without changes after XCUI authorization. The private handoff records the system-level accessibility checks that remain manual.

## 2026-12-10 · SUM-032 · Finish Colonna verification

- The full macOS scheme passed: 155 unit tests, 2 existing expected issues, and 49 UI tests. This includes the sidebar no-results heading, inspector keyboard shortcut, and the 24 pt screenshots. The narrow-window total and empty-note prompt are both fully visible.
- Result bundle: `/tmp/sumline-colonna-final.xcresult`. VoiceOver listening and system-level accessibility checks are recorded in the private project handoff.

## 2026-12-10 · SUM-032 · Colonna integration and verification

- Integrated the existing Colonna work and local toolbar changes into `redesign/colonna` at `f0523c1`. The unit suite ran 157 cases with two existing expected issues and no unexpected failures.
- The working tree also contains the app icon, sidebar search and contrast changes, and the remaining screenshot and audit fixtures. Current captures and audits passed for the existing editor states and the 590-point window. The narrow-window inspector shortcut failure reproduced in both runs. The latest sidebar test also failed to find the visibly rendered no-results heading. The full UI suite is pending.
- Test result: `/tmp/sumline-colonna-P5-states-2.xcresult`. Removed the two test preference keys after the run. The private project handoff lists the open decisions and manual checks.

## 2026-12-07 · SUM-032 · Rounded editor selection follow-up

- Sampled the dark selection colors from the screenshot. The editor uses AppKit's native selection and a layout manager that draws a rounded background for each selected line. Inspector tint gives way under selected text, and light and increased-contrast palettes stay in `SumlineAppearance`.
- Verified single-word and multiline selections in the light and dark QA builds. The full scheme ran 152 unit cases with two existing expected issues and 18 passing UI tests, including a regression for replacing a selected word and undoing the edit.

## 2026-12-07 · SUM-032 · Heading caret and Backspace follow-up

- Reproduced the caret landing on the hidden Markdown markers and Backspace deleting the preceding line break. The editor now places a caret after the hidden prefix. Backspace removes the prefix as one undoable edit and renumbers later sections.
- The regression UI test reproduced both issues before the fix and passed afterward. Full scheme verification covered 151 unit cases (two existing expected issues) and 17 passing UI tests.

## 2026-12-07 · SUM-032 · Colonna notes redesign QA · IN_REVIEW

- **Branch:** `redesign/colonna`, starting from `aeb4e4f` and the existing uncommitted redesign. Fixes are uncommitted.
- **Changes:** Reconcile the gallery selection with search and categories, keep keyboard selection visible, adapt the gallery to narrow windows, and advance through missing fields on Return. Show receipt results for computed assignments that refer to template fields directly. Preserve editor space when resizing the window. Place the caption below all title lines and use a compact sidebar row when the title and total need more room.
- **Automated verification:** Full Xcode scheme on macOS 27.2.1 / Xcode 27.0 with a separate app bundle identifier. 151 unit cases (two expected issues in the existing syntax golden tests), 16 UI tests passed, zero unexpected failures. The bare clock time and `prev * 2` cases remain the existing engine issues.
- **Exploratory verification:** Before and after screenshots for search, resize, compact gallery, wrapped title, sidebar totals and missing receipt results. Test data covered note creation, renaming, duplication, deletion and undo, Inspector jumps, a 315-line document, CRLF import, `.sumline` round-trip, Markdown/PDF export, and light/dark appearance with a separate 24 pt check. UI tests used temporary notes and templates.
- **Remaining manual checks:** VoiceOver speech/navigation and Reduce Motion under the macOS accessibility settings.

## 2026-12-02 · SUM-006 · Golden tests for Syntax.md and PRD examples · IN_REVIEW

- **Changes:** new `SumlineTests/Core/SyntaxGoldenTests.swift` (15 tests, parameterized): arithmetic, bases, bitwise, scales, percentages, blocks, subtotal/total example, units and prefixes, currency symbols/names, BGN fixed rate, functions, user functions, relative dates, Unix time, time zones. PRD §17 stays covered by `SumlineTests.prdAcceptancePrototype`.
- **Verification:** `-only-testing:SumlineTests/SyntaxGoldenTests` passes (known issues below recorded with `withKnownIssue`). Build needed `-derivedDataPath build/dd` and an unsandboxed run.
- **Documented gaps (engine differs from Syntax.md wording):** (1) `prev` works only as a whole line; `prev * 2` gives "Unknown variable: prev". (2) A bare clock time (`2:30`, `2:30 pm`) is not a calculation; only `9:00 in New York` works. `withKnownIssue` fails when a gap is fixed, so the test must then be updated.
- **Not covered:** Templates, Keyboard and click-to-copy sections (not engine); crypto and live ECB conversions (need rates); `sum in USD - 4%` (already covered by `convertsAndDiscountsSum`).
- **Open (resolved):** the full unit run crashed the test host (3-5 restarts, unrelated tests failing). Cause: `guardsNestingDepth` overflowed the stack of a parallel test thread with `maxDepth = 100` (debug frames in `parseBitwise`/`parseExpression`). Fixed by `maxDepth = 32` in `ExpressionParser.swift` (uncommitted, SUM-005 follow-up). Full run now: 136 tests passed, 0 restarts, 2 known issues (the gaps above).

## 2026-12-02 · SUM-002 · Measure test coverage · IN_REVIEW

Run by Claude on the maintainer's request (task owner: Codex). No source changes.

- **Base:** `main` at `d456fb4`, Xcode 27.0, macOS 27.2.
- **Command:** `xcodebuild -project Sumline.xcodeproj -scheme Sumline -destination 'platform=macOS' -only-testing:SumlineTests -enableCodeCoverage YES -derivedDataPath /tmp/sum002-cov/dd -resultBundlePath /tmp/sum002-cov/r.xcresult test CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=`, then `xcrun xccov view --report`.
- **Result:** `** TEST SUCCEEDED **`, 119 unit tests, 0 failures.

| Scope | Line coverage |
|---|---|
| `Sumline/Core` (9 files) | **98.72%** (1230/1246) |
| `Sumline.app` overall (52 files) | **50.50%** (3934/7790) |

Core per file: CalculatorEngine 97.74%, ExpressionParser 99.33%, Tokenizer 99.39%, UnitConverter 97.03%; MathFunction, SyntaxHighlighter, TimeZoneResolver, UserFunction, CalculatorError 100%.

Largest gaps (unit tests only, so UI files are partly exercised by UI tests, not counted here): `UI/SumToolsPanel` 0% (0/349), `Templates/TemplateGalleryView` 0% (0/420), `Templates/TemplatePreviewView` 0% (0/277), `Templates/TemplateFieldsView` 0% (0/194), `UI/CompletionPopup` 0% (0/132), `UI/SumlineSettings` 3% (14/461), `AI/SumlineReceiptService` 10% (11/108), `UI/TextWaveController` 12% (33/276), `UI/GhostTextEditor` 38% (217/574), `UI/CalculatorWorkspaceView` 43% (326/762).

**Caveats:** unit tests only; UI tests (SUM-001) not included. The "Core" figure is the sum of the nine files in `Sumline/Core`, computed by hand from the xccov per-file lines. `Models/` (engine values and units) is outside that figure; its files range 81–100%.

- **Update, same day, tree with the parser depth cap at 32 and the new `SyntaxGoldenTests`:** full scheme (unit + UI) `** TEST SUCCEEDED **`, 147 passed, 0 failed, 2 expected failures (documented `Syntax.md` gaps, SUM-006). Coverage: `Sumline/Core` 98.65% (1243/1260), whole app 68.67% (5359/7804). Earlier runs on `0475f9a` (cap at 100) crashed the test runner on deep nesting and in 2 performance tests; the cap change fixed them. The depth change and golden tests were committed by Claude after Codex's session ended.

**Open:** none.

