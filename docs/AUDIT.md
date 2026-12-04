# Audit findings

Initial baseline audit by Claude on 2026-11-24 at `c5016cf`. Light pass: build, unit tests and targeted code reading, not a full line-by-line review. **Confirmed** = reproduced or read in code; **Suspected** = needs a test to confirm.

Severity: Critical · High · Medium · Low.

| ID | Severity | Status | Area | Finding |
|---|---|---|---|---|
| A-001 | Medium | Fixed (SUM-004; 0 warnings in CI on 2026-12-04) | Quality | 10 Swift concurrency warnings |
| A-002 | Medium | Fixed (SUM-005) | Robustness | No nesting-depth limit in the recursive parser |
| A-003 | Medium | Fixed (unit tests since PR #1; UI tests in CI from SUM-011) | CI/Release | CI had never run: no hosted macOS runner picked up the job |
| A-004 | Medium | Open (automated part done 2026-12-02) | Accessibility | Manual accessibility checks never done; VoiceOver and keyboard-only still open |
| A-005 | Low | Fixed (SUM-007, SUM-008) | Localization | Italian string in the UI; UI test checks an Italian label |
| A-006 | Low | Fixed (SUM-008) | Quality | Test file name still uses the old internal name |
| A-007 | Low | Confirmed | Accessibility | Error bar text has a fixed size |
| A-008 | Low | Confirmed | Docs | README does not describe features added since 2026-11-05 and has no screenshots |
| A-010 | Low | Confirmed | Accessibility | Two template gallery text fields have no accessibility description |
| A-011 | Low | Confirmed | Accessibility | Accent text in light mode is 4.01:1, below WCAG AA; accent/result/error have no Increase Contrast variant |
| A-012 | Low | Suspected | Accessibility | Unlabeled groups and a `moreActions` menu without a press action in the audit |
| A-013 | Low | Suspected | UI | Template gallery list looks clipped at the left edge in a window screenshot |
| A-009 | Medium | Confirmed (fixed in SUM-015, in review) | Release | Release zip carried AppleDouble `._` files that break the signature when extracted with `unzip` |
| A-014 | Medium | Fixed (SUM-006) | Engine | IANA time zone names (`now in Europe/Rome`) never worked |
| A-015 | Low | Confirmed | Export | A backtick in a line breaks its Markdown export cell |
| A-016 | Medium | Confirmed | Release | Release builds carry the debug-only `get-task-allow` entitlement |

## A-001 · Swift concurrency warnings
- **Evidence:** unit-test build on 2026-11-24: `SumlineSettings.swift:46,47,49,53,56,59` (main actor–isolated static keys used from a nonisolated context) and `WaveSampleView.swift:34` (main actor–isolated `init(textView:)` called from a nonisolated context).
- **Impact:** Errors under Swift 6 language mode; PRD Done criteria require no new Swift 6 warnings.
- **Remediation:** Mark the keys `nonisolated static let` (they are constants) and make the `WaveSampleView` call site main-actor isolated. Codex, small task.

## A-002 · Parser recursion depth
- **Evidence:** `Core/ExpressionParser.swift` parses parentheses and function arguments recursively (`parseExpression()` at lines 25, 180–213) with no depth guard; user-function recursion is guarded (line 229), nesting is not.
- **Impact:** A pasted or imported note with thousands of nested parentheses might overflow the stack and crash. The PRD requires huge or malicious input not to crash.
- **Confirm:** unit test evaluating `String(repeating: "(", count: 10_000) + "1" + String(repeating: ")", count: 10_000)`.
- **Result 2026-12-02:** Confirmed: the test process crashed with 10,000 nested parentheses. Fixed with a depth cap of 32 (parentheses, function arguments, chained unary minus) that throws `CalculatorError.tooDeeplyNested`; test `guardsNestingDepth`. Follow-up: a cap of 100 passed alone but still overflowed the 512 KB stack of a parallel test thread in debug builds (crash in `parseBitwise`, test host restarted 3-5 times); 32 fixes it.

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

## A-012 · Unlabeled groups and menu action (Suspected)
- **Evidence:** audit reports Groups without description (workspace container 721×512; three 232×19 groups and the 760×520 container in the gallery), a Parent/Child mismatch with no element, and `moreActions` (SwiftUI `Menu` in the toolbar) "missing action equivalent to click".
- **How to confirm:** VoiceOver: does `moreActions` open with VO-Space and announce "More"? Do the gallery groups announce anything useless? SwiftUI menus usually expose `AXShowMenu`, not `AXPress`, so this may be a false positive.

## A-013 · Gallery list clipped at the left (Suspected)
- **Evidence:** `gallery-light` screenshot shows section headers cut ("ersonal finance", "Vork and freelance") and icons touching the left edge.
- **How to confirm:** open ⌘N and look; it may be how `windows.firstMatch` crops the sheet, not the real layout.

## A-014 · IANA time zone names
- **Evidence (2026-12-04):** a golden test showed `now in Europe/Rome` → "Unknown variable: now". `CalculatorEngine.clockTime` matches the lowercased line and `TimeZoneResolver.zone(named:)` passed `europe/rome` to the case-sensitive `TimeZone(identifier:)`. Syntax.md documents the IANA form.
- **Fix:** case-insensitive lookup in `knownTimeZoneIdentifiers` when the exact identifier fails; case added to `SyntaxGoldenTests.dates`.

## A-015 · Backticks in Markdown export
- **Evidence:** `Notes/NoteExport.swift:24` wraps each line in single backticks and `cell` (line 39) escapes only `|`, so a line containing a backtick closes the code span early. Read in code during SUM-009; not reproduced in a Markdown viewer.
- **Remediation:** use a backtick fence longer than the longest run in the line (CommonMark), padded with spaces when the line starts or ends with a backtick; add a case to the `markdown` test.

## A-016 · Debug entitlement in release builds
- **Evidence (2026-12-04, `scripts/release.sh` ad-hoc path on `main`, Xcode 27.0):** `codesign -d --entitlements -` on the built app lists `com.apple.security.get-task-allow = true` next to app-sandbox, network client and user-selected files. Notarization rejects apps with this entitlement.
- **Not a fix:** `CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO` removes it but also removes the sandbox entitlements, because the project has no `.entitlements` file and Xcode injects them from build settings (tried on 2026-12-04; app shipped with no entitlements).
- **Remediation options:** an explicit `Sumline.entitlements` with the three sandbox keys and `CODE_SIGN_INJECT_BASE_ENTITLEMENTS = NO` for Release; or check whether a Developer ID archive already omits it (needs a certificate, D-017). In both cases `release.sh` should fail if `get-task-allow` is present or `app-sandbox` is missing.

