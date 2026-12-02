# Audit findings

Initial baseline audit by Claude on 2026-11-24 at `c5016cf`. Light pass: build, unit tests and targeted code reading, not a full line-by-line review. **Confirmed** = reproduced or read in code; **Suspected** = needs a test to confirm.

Severity: Critical · High · Medium · Low.

| ID | Severity | Status | Area | Finding |
|---|---|---|---|---|
| A-001 | Medium | Confirmed | Quality | 10 Swift concurrency warnings |
| A-002 | Medium | Confirmed | Robustness | No nesting-depth limit in the recursive parser |
| A-003 | Medium | Resolved on a branch (merge pending) | CI/Release | CI had never run: no hosted macOS runner picked up the job |
| A-004 | Medium | Open | Accessibility | Manual accessibility checks never done |
| A-005 | Low | Confirmed | Localization | Italian string in the UI; UI test checks an Italian label |
| A-006 | Low | Confirmed | Quality | Test file name still uses the old internal name |
| A-007 | Low | Confirmed | Accessibility | Error bar text has a fixed size |
| A-008 | Low | Confirmed | Docs | README does not describe features added since 2026-11-05 and has no screenshots |
| A-009 | Medium | Confirmed (fixed in SUM-015, in review) | Release | Release zip carried AppleDouble `._` files that break the signature when extracted with `unzip` |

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
- **Update 2026-11-24:** Both CI runs so far (2026-11-04, run 41863120319; 2026-11-24, run 45420757981) failed after 15 minutes with "The job was not acquired by Runner of type hosted even after multiple attempts" and GitHub warnings about macOS arm64 capacity. No step ran: **CI has never built or tested the project**, so whether the hosted image has Xcode 27 is still unknown.
- **Update 2026-12-02:** With `runs-on: xcode-27` (SUM-003, `11aa9b8`), PR run 46916719435 on `codex/sum-003-ci-xcode-27` succeeded: job picked up in 38 s, unit tests step 1 min 36 s (public API). Fixed once that branch is merged. UI tests are added to CI in SUM-011, not yet run there.
- **Remediation options (maintainer decides):** re-run later to see if capacity recovers; target a specific hosted image instead of `macos-latest` once one with Xcode 27 is confirmed; or a self-hosted runner on the maintainer's Mac (on a public repo, restrict it so pull requests from forks cannot run on it). Until CI runs, keep local test runs as the gate and do not add a CI badge.

## A-004 · Manual accessibility verification
- **Evidence:** Planning notes and the 2026-11-03 UI audit list VoiceOver, Increase Contrast, Reduce Motion, 24 pt editor and 100+ line notes as not verified.
- **Remediation:** Claude runs the checklist in DESIGN_SYSTEM.md on a build; findings become tasks.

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
