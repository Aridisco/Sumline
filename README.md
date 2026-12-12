# Sumline

A notepad calculator for macOS. Write calculations as plain text, one per line, and see each result next to it. Variables, units, currencies, dates and time zones update as you type.

```
# Weekend trip
People = 2
Hotel = 140 EUR
Meals = 35 EUR per person
Subtotal = Hotel + Meals * People        210 EUR
Discount = 10%                           10%
Total = Subtotal - Discount              189 EUR

1.5 kg in pounds                         3.3069 lb
2:30 pm HKT in Berlin                    Tue 7:30 AM Berlin
```

## Features

- **Line-by-line evaluation** with variables, percentages, `sum`/`avg`/`subtotal` blocks, comments and labels.
- **Your own functions:** `f(x) = …` in a note, or in a library shared by all notes.
- **Templates:** ⌘N opens a gallery of ready-made notes (budgets, quotes, trips, recipes…) with fields to fill in; save any note as a template.
- **Errors that say what to fix:** each broken line shows its diagnostic ("Missing a number after +."), and lines that depend on it point at the line that broke.
- **Units and conversions:** length, mass, volume, time, data (bits, bytes, KiB…), area, angles and temperature, with SI prefixes (`5 Mm`, `20 µs`) and compound rates (`0.08 EUR/km`).
- **Currencies and crypto:** every European Central Bank currency (31, with symbols and names) at daily rates, and ten coins (`1 BTC in USD`) at CoinGecko prices fetched only when a note names one. Rates are cached; stale ones are marked `≈`.
- **Math functions**, scales (`5k`, `2M`), dates (`today + 2 weeks`) and time zones (`now in Tokyo`).
- **Programmer math:** binary, octal and hex input and output (`0x1F in bin`), bitwise operators (`&`, `|`, `xor`, `<<`, `>>`) and scientific notation (`5300 in sci`).
- **Notes** saved locally, with search, rename, duplicate, delete with undo, and `.sumline` files you can open from Finder. `.numi` and plain-text files can be imported; notes export as Markdown or PDF and print with their results.
- **Editor help:** colored numbers, units, variables and functions, a completion list, and click-to-copy results.
- **Native macOS:** Colonna light and dark themes with monospaced headings, results that stay aligned with wrapped lines, keyboard shortcuts, a menu bar extra and a global ⌃⌥N hotkey.
- **Suggested fixes** that replace the broken line; obvious ones (a trailing operator, a name with spaces, a missing parenthesis) work without AI.
- **Optional on-device AI** (Apple Intelligence): fixes for the rest, explanations, scenarios and receipt import. Every suggestion is reviewed before it changes a note, and numbers always come from the deterministic engine.

The full syntax is in [docs/Syntax.md](docs/Syntax.md). The original requirements and research (in Italian, historical) are in [docs/PRD.md](docs/PRD.md).

## Requirements

- macOS 27 or later (Apple silicon).
- Xcode 27 or later to build.
- AI features need a Mac with Apple Intelligence turned on; everything else works without it.

## Build and run

The macOS widget is embedded in the app. To share live results, sign both targets with the same development team and set these two build settings for the project:

```text
SUMLINE_WIDGET_APP_GROUP = <TEAM_ID>.com.arielefumagalli.sumline.widgets
SUMLINE_WIDGET_ENTITLEMENTS = Sumline-AppGroups.entitlements
```

The default ad-hoc build and test configuration leaves widget data sharing disabled.

```bash
git clone https://github.com/Aridisco/Sumline.git
cd Sumline
open Sumline.xcodeproj
```

Select the **Sumline** scheme and run (⌘R). To build and test from the command line:

```bash
xcodebuild -project Sumline.xcodeproj -scheme Sumline -destination 'platform=macOS' test
```

Code signing uses Xcode's automatic signing; pick your own team in the target's Signing & Capabilities if Xcode asks.

## Project layout

| Folder | Contents |
|---|---|
| `Sumline/Core` | Tokenizer, parser, evaluator, units, functions, time zones; pure Swift, no UI |
| `Sumline/Models` | Values, lines, units, currency rates |
| `Sumline/Notes` | Note model and file-backed store |
| `Sumline/Rates` | ECB rate and CoinGecko price fetching and cache |
| `Sumline/UI` | SwiftUI views, the AppKit text editor bridge, commands, settings |
| `Sumline/AI` | Optional on-device AI features |
| `SumlineTests`, `SumlineUITests` | Swift Testing unit tests and XCTest UI tests |
| `scripts` | Release script |

## Releases

`scripts/release.sh` builds a Release copy and packages it as a zip. With a Developer ID certificate and a notarytool profile it also signs, notarizes and staples it; see the comments at the top of the script.

## Privacy

No accounts, analytics or tracking. Notes stay on your Mac; the only network requests fetch exchange rates (ECB) and, when a note names a coin, crypto prices (CoinGecko). Neither request contains your notes. Details in [PRIVACY.md](PRIVACY.md).

## Acknowledgements

Sumline follows the "notepad calculator" idea popularized by apps such as Numi and Soulver. It is an independent implementation: no code, names or assets from those apps are used.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Report security issues as described in [SECURITY.md](SECURITY.md). Changes are listed in [CHANGELOG.md](CHANGELOG.md), and technical docs are in [docs/](docs/ARCHITECTURE.md).

## License

[MIT](LICENSE)
