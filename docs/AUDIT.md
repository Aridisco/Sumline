# Audit findings

Initial baseline audit by Claude on 2026-11-24 at `c5016cf`. Light pass: build, unit tests and targeted code reading, not a full line-by-line review. **Confirmed** = reproduced or read in code; **Suspected** = needs a test to confirm.

Severity: Critical · High · Medium · Low.

| ID | Severity | Status | Area | Finding |
|---|---|---|---|---|
| A-001 | Medium | Resolved | Quality | 10 Swift concurrency warnings |
| A-002 | Medium | Resolved | Robustness | No nesting-depth limit in the recursive parser (guarded by SUM-005, merged) |
| A-003 | Medium | Confirmed | CI/Release | CI covers unit tests only (Xcode 27 runner fixed on 2026-12-04); UI test job added by SUM-011, not yet run on GitHub |
| A-004 | Medium | Open (automated part done 2026-12-02) | Accessibility | Manual accessibility checks never done; VoiceOver and keyboard-only still open |
| A-005 | Low | Confirmed | Localization | Italian string in the UI; UI test checks an Italian label |
| A-006 | Low | Confirmed | Quality | Test file name still uses the old internal name |
| A-007 | Low | Confirmed | Accessibility | Error bar text has a fixed size |
| A-008 | Low | Confirmed | Docs | README does not describe features added since 2026-11-05 and has no screenshots |
| A-010 | Low | Resolved | Accessibility | Two template gallery text fields have no accessibility description |
| A-011 | Low | Resolved | Accessibility | Accent text in light mode was 4.01:1 on the old palette; the current palette passes (6.86:1) and has Increase Contrast variants |
| A-012 | Low | Resolved (2026-12-18; spoken VoiceOver not listened to) | Accessibility | Unlabeled groups and a `moreActions` menu without a press action in the audit |
| A-013 | Low | Resolved (obsolete) | UI | Template gallery list clipped at the left edge; the list no longer exists after the redesign |
| A-009 | Medium | Confirmed (fixed in SUM-015, in review) | Release | Release zip carried AppleDouble `._` files that break the signature when extracted with `unzip` |

## A-001 · Swift concurrency warnings
- **Evidence:** unit-test build on 2026-11-24: `SumlineSettings.swift:46,47,49,53,56,59` (main actor–isolated static keys used from a nonisolated context) and `WaveSampleView.swift:34` (main actor–isolated `init(textView:)` called from a nonisolated context).
- **Impact:** Errors under Swift 6 language mode; PRD Done criteria require no new Swift 6 warnings.
- **Remediation:** Mark the keys `nonisolated static let` (they are constants) and make the `WaveSampleView` call site main-actor isolated. Codex, small task.

## A-002 · Parser recursion depth
- **Evidence:** `Core/ExpressionParser.swift` parses parentheses and function arguments recursively (`parseExpression()` at lines 25, 180–213) with no depth guard; user-function recursion is guarded (line 229), nesting is not.
- **Impact:** A pasted or imported note with thousands of nested parentheses might overflow the stack and crash. The PRD requires huge or malicious input not to crash.
- **Confirm:** unit test evaluating `String(repeating: "(", count: 10_000) + "1" + String(repeating: ")", count: 10_000)`.
- **Remediation if confirmed:** depth counter with a clear `CalculatorError`.

## A-003 · CI coverage
- **Evidence:** `.github/workflows/ci.yml` runs `-only-testing:SumlineTests` on `macos-latest` and picks the newest Xcode on the runner. The project needs Xcode 27. The 13 UI tests never run in CI.
- **Update 2026-12-04:** both `main` runs (2026-11-04, 2026-11-24) were cancelled after 15 minutes waiting for a `macos-latest` runner (still macOS 26). A later `macos-latest` run on 2026-12-04 got Xcode 26.6 and could not read the project. PR #1, merged on 2026-12-04, moves the job to `runs-on: xcode-27` (Xcode 27.1); `main` is green. UI tests in CI remain open (SUM-011).
- **Remediation:** Verify a run on GitHub; pin a runner image with Xcode 27; try UI tests in CI and document the outcome.

## A-004 · Manual accessibility verification
- **Evidence:** Planning notes and the 2026-11-03 UI audit list VoiceOver, Increase Contrast, Reduce Motion, 24 pt editor and 100+ line notes as not verified.
- **Remediation:** Claude runs the checklist in DESIGN_SYSTEM.md on a build; findings become tasks.
- **Update 2026-12-02 (SUM-010, automated pass on `c597024`):** XCUI `performAccessibilityAudit(for: .all)` on the workspace (light, dark, 24 pt, 120-line note) and the template gallery; window-only screenshots (`workspace-light`, `workspace-dark`, `workspace-24pt`, `long-note-120-lines`, `gallery-light`, published to the Tutti project on 2026-12-02). Results:
  - Contrast audit: **0 issues** in light and dark.
  - 120-line note pasted at once: all results shown, `result-119` present after 1.6 s; scrolling and colors fine.
  - 24 pt: editor and results scale; the results column truncates long errors (`Unknown v…`), the full text stays in the error bar, which does not scale (A-007).
  - Reduce Motion (read in code): honored in `CalculatorDocumentView.swift:99`, `CalculatorWorkspaceView.swift:226`, `ResultLineView.swift:24,40-41`, `TextWaveController.swift:58`. Not toggled live (system setting).
  - Increase Contrast (read in code): only syntax colors have high-contrast variants (`SumlineAppearance.swift:41-45`); see A-011.
  - Audit noise ignored: system "emoji & symbols" popup and Touch Bar elements.
  - New findings: A-010, A-011 (Confirmed, task SUM-032), A-012, A-013 (Suspected).
- **Still manual (maintainer, ~10 min):** (1) VoiceOver on: move through toolbar, editor, results column; each result reads "Result: …", errors read with their message, `moreActions` announces a name. (2) Keyboard only with Full Keyboard Access: reach every toolbar button, open and close the gallery, sidebar and SumTools. (3) Increase Contrast on: check accent, result and error text stay readable. (4) Reduce Motion on: new note and results appear without scale/bounce.

## A-005 · Italian text in an English-only app
- **Evidence:** `UI/CalculatorWorkspaceView.swift:412` fallback message "Nessun risultato deterministico disponibile."; `SumlineUITests/SumlineUITests.swift:19` asserts an element named "Input rapido" does not exist, which can never fail and tests nothing.
- **Remediation:** English string in the String Catalog; replace or remove the assertion. Engine error messages are also not in `Localizable.xcstrings`.
- **Status (2026-12-02):** UI fallback fixed in SUM-007 (`String(localized: "No calculation result is available.")`, in review). Re-checked: `CalculatorError.errorDescription` (`Core/CalculatorError.swift`) returns plain English literals, so no engine message is in the String Catalog. Left as is on purpose: `CalculationLine.swift:13` compares against `incompatibleUnits.localizedDescription` and `SumlineAIService.swift:102` matches the `"Unknown variable: "` prefix, so translated messages would break that logic. Localizing them needs typed errors on `CalculationLine` first; not needed while the app is English-only (D-008). The "Input rapido" assertion was removed in SUM-008 (in review).

## A-006 · Old internal name in tests
- **Evidence:** `SumlineTests/SumlineTests.swift:598` uses `numa-unreadable-…` as a temp file name.
- **Remediation:** Rename to `sumline-unreadable-…`.
- **Status (2026-12-02):** Renamed in SUM-008 (in review).

## A-007 · Error bar font
- **Evidence:** `UI/CalculatorDocumentView.swift:85` uses `.font(.callout)`; the editor size comes from Settings, so the bar does not follow it (noted in the 2026-11-03 UI audit).
- **Remediation:** Decide with the maintainer whether the bar should follow the editor size.

## A-008 · README gaps
- **Evidence:** README Features stop at the 2026-11-04 state (templates, subtotal, exports, user functions, syntax colors and completion are missing); no screenshots; no links to contribution or security docs (added in this initialization).
- **Remediation:** Feature list updated in this initialization; screenshots need the maintainer (light and dark).

## Checked, no finding

- No secrets, certificates or profiles tracked; `build/` and `dist/` ignored. Release script reads credentials only from environment variables and a keychain notary profile.
- Only HTTPS endpoints in code (ECB feed; CoinGecko).
- App Sandbox and hardened runtime enabled; network limited to outgoing; files limited to user-selected.
- Privacy manifest and `PRIVACY.md` describe the same two network requests.
- No third-party dependencies.
- One `fatalError` (`CompletionPopup.swift:123`, unused `init(coder:)`) and one force cast (`NoteExport.swift:86`, `NSPrintInfo.copy()`) — both safe in practice.

## A-009 · Release zip breaks the signature with some unzip tools
- **Evidence (2026-12-02, clean clone at `f72d79b`):** `scripts/release.sh` zipped with `ditto -c -k --keepParent`, which stores the `com.apple.provenance` extended attribute of 13 bundle files as `._*` entries. Extracted with `ditto -x -k` (Archive Utility) → `codesign --verify --deep --strict` OK; extracted with `unzip` → `a sealed resource is missing or invalid`.
- **Impact:** users who unpack with `unzip` or a third-party archiver get an app that macOS treats as damaged.
- **Remediation:** zip with `--norsrc --noextattr` (SUM-015). After the change both extraction methods verify and the zip has no `._` entries.

## A-010 · Gallery text fields without accessibility description
- **Evidence (2026-12-02):** XCUI audit, type `sufficientElementDescription`: `templateSearch` TextField and "Describe a template to generate" TextField (`Templates/TemplateGalleryView.swift:64,169`) are "missing useful accessibility information".
- **Remediation:** `.accessibilityLabel` on both fields (SUM-032).

## A-011 · Accent color on text below WCAG AA in light mode
- **Evidence (2026-12-02, computed with the WCAG formula):** `accentColor` light `#C15F3C` is 4.01:1 on `canvas` and 3.64:1 on `sidebar`. It colors text in `Templates/TemplateFieldsView.swift:24` (Templates back button) and `Templates/TemplatePreviewView.swift:65` (category label). The other text colors pass: result 5.14, error 5.49, secondary ink 5.15, preview 5.13 on light canvas. The XCUI contrast audit did not flag these views (it did not run on the fields view; the preview sits on the sheet background, not measured).
- **Also:** accent, result, error, secondary ink and preview have no Increase Contrast variant, unlike syntax colors.
- **Remediation:** SUM-032; color change needs maintainer approval.

## A-012 · Unlabeled groups and menu action (Resolved 2026-12-18)
- **Evidence:** audit reports Groups without description (workspace container 721×512; three 232×19 groups and the 760×520 container in the gallery), a Parent/Child mismatch with no element, and `moreActions` (SwiftUI `Menu` in the toolbar) "missing action equivalent to click".
- **How to confirm:** VoiceOver: does `moreActions` open with VO-Space and announce "More"? Do the gallery groups announce anything useless? SwiftUI menus usually expose `AXShowMenu`, not `AXPress`, so this may be a false positive.

## A-013 · Gallery list clipped at the left (Suspected)
- **Evidence:** `gallery-light` screenshot shows section headers cut ("ersonal finance", "Vork and freelance") and icons touching the left edge.
- **How to confirm:** open ⌘N and look; it may be how `windows.firstMatch` crops the sheet, not the real layout.

## Re-check 2026-12-17 (after the redesign, at `0a9cee9`)
- **A-001 · Resolved.** Unit-test build of `0a9cee9` with the command in `AGENTS.md`: 180 tests passed (2 known issues). No Swift concurrency or actor-isolation warnings: `SumlineSettings.swift` and `WaveSampleView.swift` are clean. The only warnings are `Text +` deprecations (macOS 26) in `UI/CalculatorDocumentView.swift:335,442`, a different issue, not tracked here.
- **A-010 · Resolved.** Both fields now carry `.accessibilityLabel`: `Templates/TemplateGalleryView.swift:70` ("Search templates") and `:226` ("Describe a template to generate"); template fields are labeled with their name at `:335`. The XCUI audit was not re-run.
- **A-011 · Resolved.** Recomputed with the WCAG formula from `SumlineAppearance.swift:35,54` (`accentTone` light `#556004`, Increase Contrast `#3F4700`): light 6.86:1 on canvas, 6.61:1 on sidebar, 6.17:1 on `#F3F3F1` (paper, sidebar with Increase Contrast); Increase Contrast 9.94 / 9.57 / 8.95. Dark `#C3EC2F`: 13.95 on canvas, 12.51 on sidebar. Error light 6.54 / 6.29, secondary ink light 7.39 / 7.11. Accent, error and ink tones now have `contrastLight`/`contrastDark` variants (`SumlineAppearance.swift:35-57`), and `AppearanceTests` measures the four modes. The two views named in the original finding (`TemplateFieldsView`, `TemplatePreviewView`) no longer exist.
- **A-012 · Still Suspected.** `moreActions` is still a SwiftUI `Menu` with `.menuStyle(.button)` (`CalculatorWorkspaceView.swift:322-328`), labeled "More". Not confirmable without VoiceOver; the gallery container now has `.accessibilityElement(children: .contain)` with the label "Templates" (`TemplateGalleryView.swift:137-138`) and the preview has "Preview" (`:312-313`), so the original unlabeled groups changed. Needs a manual VoiceOver pass (A-004).
- **A-013 · Resolved (obsolete).** The gallery is now a `LazyVGrid` of mini receipts (`TemplateGalleryView.swift:132`) with horizontal padding 12-20 pt; the section-header list in the screenshot is gone. Not re-screenshotted.

## Re-check 2026-12-18 · A-012 on the live accessibility tree
- **Method:** temporary unit tests inside the app host (deleted afterwards) walked the accessibility nodes of the real window and of `TemplateGalleryView` hosted offscreen. The screen was locked and Automation Mode needs the maintainer's authentication, so XCUI and an external `AXUIElement` client could not be used (the external client saw the app but no window).
- **`moreActions`:** role `AXMenuButton` ("menu button"), identifier `moreActions`, `AXTitle` "More", `AXHelp` "More". `AXDescription` is empty, unlike `newCalculation` ("New Calculation") and `sumTools` ("SumTools"); an explicit `.accessibilityLabel("More")` on the `Menu` did not change that, because SwiftUI exposes a menu button's name as its title. The node responds to `accessibilityPerformPress` and `accessibilityPerformShowMenu`, as the two buttons beside it do. The action names were not listed one by one (the call returned an empty list for every SwiftUI node, buttons included). Menu opening and its labelled items rest on `SumlineScreenshotTests`/`SumlineUITests.testContextualActionsReplaceTheRemovedCommandBar`, which clicks `moreActions` and finds "Import Receipt or Document…" (last run before 2026-12-18; not re-run today).
- **Template gallery:** no unlabeled group. The tree is the window container (1000×700, the hosting view), the search field "Search templates", four category buttons labelled with name and count ("All, 14", …), the heading "New from template", the group "Templates" holding 14 buttons labelled with each template's name, the field "Describe a template to generate", the group "Preview", and Cancel / "Create Blank Note".
- **Verdict:** the original findings do not reproduce. Not done: listening to VoiceOver speak "More, menu button" and walking the gallery by ear (A-004 stays open for that).
