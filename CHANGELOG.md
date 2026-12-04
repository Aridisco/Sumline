# Changelog

User-facing changes. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). There is no tagged release yet; `MARKETING_VERSION` in the project is `1.0`. Entries below are reconstructed from Git history.

## [Unreleased]

### Added
- Template gallery on ⌘N with built-in and user templates, `{{Field}}` placeholders and live previews (2026-11-05 to 2026-11-09).
- `subtotal`, click-to-copy results, export as Markdown and PDF, user-defined functions `f(x) = …` and a global function library (2026-11-05).
- Editor syntax colors, scientific/engineering notation setting and a completion list for variables, units and functions (2026-11-06, 2026-11-08).
- Every ECB currency with symbols and names, and crypto prices from CoinGecko fetched only for notes that name a coin (2026-11-04).
- `root(n, x)`, `fromunix`, bitwise operators (`&`, `|`, `xor`, `<<`, `>>`), SI prefixes, bits vs bytes, binary bytes, pint, fl oz, `em` and `ppi` (2026-11-04).
- Binary, octal and hex input and output; scientific notation as `5.3 × 10³` (2026-11-03).
- SumTools: a Writing Tools–style popover (⌘J) that fixes, tidies, explains or edits the whole note, with an animated preview (2026-11-03, 2026-11-04).
- Compound units (`450 km * 0.08 EUR/km`, `m × m → m²`) and AI suggestions on any line (2026-11-03).
- Settings with General, AI and Behavior tabs; new app icon (2026-11-03).

### Changed
- Warm ivory and clay theme with serif headings; system sidebar and toolbar with Liquid Glass; plainer interface copy (2026-11-03).
- Precise engine error messages, and lines that depend on a broken variable point at the line that broke (2026-11-03).
- Obvious fixes work without AI and replace the broken line (2026-11-03).

### Fixed
- The release zip no longer breaks the app's signature when unpacked with `unzip` or other archivers (2026-12-02).
- The clipboard Explain fallback message was in Italian; it is now in English (2026-12-02).
- A line with thousands of nested parentheses, minus signs, powers or function names shows an error instead of crashing (2026-12-04).
- Time zones written as IANA names (`now in Europe/Rome`) work; they failed because the line was lowercased first (2026-12-04).

## Initial version — 2026-11-02

- Multiline calculation editor with aligned results, variables, percentages, `sum`/`avg` blocks, comments and labels.
- Units, ECB exchange rates with cache and stale markers, dates and time zones, math functions and scales.
- Local notes with search, rename, duplicate and delete; `.sumline` files; `.numi` and text import.
- Light and dark themes, keyboard shortcuts, menu bar extra, global hotkey.
- Optional on-device AI (Apple Intelligence) for fixes, explanations and receipt import, always reviewed before changing a note.
