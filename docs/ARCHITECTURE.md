# Architecture

Verified against `main` at `c5016cf` on 2026-11-24 unless marked otherwise. About 6,700 lines of Swift in the app target, no third-party dependencies.

## Platform and build

| Item | Value |
|---|---|
| Target | macOS 27.0, Apple silicon |
| Toolchain | Xcode 27.0 (27A266a) verified locally |
| Language | Swift, language mode 5, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, approachable concurrency |
| Sandbox | App Sandbox on, hardened runtime on, outgoing network on, user-selected files read/write (build settings; no `.entitlements` file) |
| Signing | `DEVELOPMENT_TEAM` empty; CI and `release.sh` sign ad-hoc |
| Version | `MARKETING_VERSION = 1.0`, build 1; no Git tags |

## Components

```
Sumline/
  SumlineApp.swift        app, scenes, commands, menu bar extra
  Core/                   Tokenizer → ExpressionParser → CalculatorEngine; CalculatorError,
                          UnitConverter, MathFunction, UserFunction, TimeZoneResolver, SyntaxHighlighter
  Models/                 CalculationLine, CalculationValue, UnitExpression, UnitIdentifier, CurrencyRates
  Rates/                  CurrencyRateStore (ECB feed, CoinGecko prices, disk cache)
  Notes/                  Note, NoteStore (notes.json), NoteExport (Markdown, PDF, print)
  Templates/              SumlineTemplate, TemplateStore, gallery, fields and preview views
  AI/                     SumlineAIService, controller, models, tools, receipts, SumTools
  UI/                     workspace, GhostTextEditor (NSTextView), results column, sidebar,
                          sheets, settings, completion popup, TextDiff, TextWaveController
SumlineTests/             SumlineTests, EditorTests, TextWaveTests (Swift Testing, 119 tests)
SumlineUITests/           13 XCTest UI tests
```

## Data flow

```
note text ─► Tokenizer ─► ExpressionParser ─► CalculatorEngine ─► [CalculationLine]
                               │                    │                  │
                   UserFunction, MathFunction   CurrencyRates     ResultsColumnView
                   UnitConverter, TimeZoneResolver               (aligned with NSLayoutManager line rects)
```

- **Engine** evaluates lines top to bottom. Assignments define variables; failed assignments are tracked so dependent lines report "Depends on X, which has an error on line N". Blocks (`sum`, `total`, `avg`, `subtotal`) look upward to a blank line or heading. User functions have a call-stack check against recursion.
- **Values** carry a number and `UnitExpression` (unit → exponent), enabling compound units and conversions with `in`. Temperatures and dates are excluded from compound units.
- **Rates**: ECB daily XML (at most every 6 hours) and CoinGecko `simple/price` (only while a note names a coin, at most every 5 minutes). Cached next to the notes; old or fallback rates prefix results with `≈`.
- **Highlighting** reuses the tokenizer (`tokenizeWithRanges`) and recolors incrementally.

## Editor

`UI/GhostTextEditor.swift` wraps `NSTextView` (TextKit 1). It handles inline ghost suggestions (Tab/→), the completion popup, serif `#` headings, error-line backgrounds and SumTools previews. Result rows follow `NSLayoutManager` geometry so they stay aligned with scrolling and wrapped lines. The SumTools apply effect uses `TextDiff` (pure, UTF-16 ranges) and `TextWaveController` (Core Animation, one layer per glyph).

## Persistence

- `Application Support/Sumline/notes.json` stores notes and folders in one archive inside the app container. Writes are atomic and edits are debounced by 500 ms. The previous array of notes remains readable and is updated on the next save. Notes with missing metadata decode with defaults. An unreadable archive is moved to `notes.unreadable-*.json` before any write, and a failed recovery move blocks saves for that session.
- User templates in `Application Support/Sumline/templates.json`; the 13 built-in templates are data in `Sumline/Templates/BuiltInTemplates.json`.
- Settings in `UserDefaults`.
- `NoteSpotlightIndex` reconciles note titles and tags with a private Core Spotlight index on launch and after successful saves. The note UUID routes a Spotlight result back to its note. Tests leave the system index alone.
- The widget reads an atomic snapshot from the App Group. The app supplies the most recently edited pinned note with a result or the latest calculation note. The snapshot contains one total and up to three rows. The widget opens the selected note via `sumline://note/<uuid>`.
- Document type `.sumline` (`com.arielefumagalli.sumline.note`, conforms to `public.plain-text`).
- PDF export previews a snapshot of the selected note's calculated results. `NoteReceipt` supplies the text copy, and `NoteExport.receiptView` is used both in the preview and for the paginated PDF. Printing uses the full note.

## AI

Optional, on-device only (Apple Intelligence via FoundationModels, per PRIVACY.md). The service builds context from the whole note with engine results. Every proposed line is re-evaluated by the engine and only accepted if it evaluates without errors; obvious fixes are produced locally without the model. Without Apple Intelligence, AI-only entries are hidden and completion falls back to rules.

## External integrations

| Service | Purpose | Data sent |
|---|---|---|
| ECB eurofxref daily XML | Fiat rates | None beyond a plain GET |
| CoinGecko `simple/price` | Ten fixed coins in EUR | Fixed list, never note content |

## CI and release

- `.github/workflows/ci.yml`: `macos-latest`, newest Xcode found on the runner, unit tests only, ad-hoc signing. Whether the runner has Xcode 27 is unverified.
- `scripts/release.sh`: Release build, `codesign --verify`, zip in `dist/`; optional Developer ID signing and notarization via environment variables.
