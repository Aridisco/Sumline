# Changelog

User-facing changes. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). There is no tagged release yet; `MARKETING_VERSION` in the project is `1.0`. Entries below are reconstructed from Git history.

## [Unreleased]

### Added
- Copy Diagnostic Info in General settings copies the app and macOS versions, Apple Intelligence status, rates age and note count for bug reports. It never includes note text or titles.
- Drag notes into folders, reorder notes and folders, and customize their icons and colors.
- Highlight selected text or the current line with ⇧⌘H. Highlights stay with the note.
- Open the Mini Window with ⌃⌥N to calculate, copy a result, or open the calculation as a note.
- A small or medium macOS widget shows a pinned note total or recent calculations when built with App Group sharing.
- Find note titles and tags in Spotlight and open the matching note in Sumline.
- Organize notes in folders, filter by tag, and pin notes to the top of the sidebar.
- Preview the note receipt before exporting it as a PDF, or copy its calculated rows as plain text.
- Empty notes rotate through four example calculations. Screen readers can read the example as editor help.
- General settings show a live calculation preview that follows the editor font size, precision, and number notation.
- Search notes by their sidebar totals with comparisons such as `> 1,000 EUR`, `< 50 kg`, or `= 16:30`.
- Calculation errors underline the affected expression. A Fix chip (⌘↩) appears on the active error line and repairs that line alone, straight into review. Fix with SumTools under the editor does the same, and right-clicking an error line offers Fix This Line; right-click also offers SumTools… to open the panel.
- Update ECB rates on demand, start with the inspector hidden, or apply SumTools changes with its effect turned off.
- Copy an explanation’s summary and steps. Open the last note from the menu bar, with its total shown beside the title.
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
- When Tidy Up stops because it would change results, the card says how many ("2 results", "1 result") and Show which marks those lines in the note until you edit it.
- The editor's right-click menu has Writing Tools and Services again.
- While a SumTools tool is working, the note stays readable but cannot be edited; Esc stops the tool and leaves the note as it was.
- The Colonna app icon uses the Sumline “i” with its lime bar. The notes sidebar shows matching and total counts during a search.
- The View menu opens and closes the inspector with ⌥⌘I. In narrow windows, the results column makes room for larger type and the empty editor prompt wraps.
- The line explanation sheet shows the line number, the note, the expression, numbered steps with the result on the right, the summary under "In words" and a Done button.
- The extracted receipt sheet looks like a printed receipt: merchant at the top, items and totals with amounts aligned on the right with two decimals, and Cancel and Add to Note with their keys.
- The AI proposal sheets (Suggested Fix, Suggestion to Review, Scenario to Review) use the same layout as the other sheets: title and reason at the top, the proposed lines in the editor font, and Cancel and the confirm button with their keys. Escape cancels. When the AI has no lines to offer, the sheet says so for every kind of proposal and Return or Escape closes it.
- Settings group their options in named sections (Display, Exchange rates, Functions; Apple Intelligence, Suggestions, SumTools; Launch, Editor, Errors, Motion). Appearance, the SumTools effect and the sidebar at launch are segmented controls. Section notes and the suggestion delay value use the darker secondary ink, so they meet text contrast. With Apple Intelligence off, "Suggestions from" shows "Rules only", the source actually in use.
- The menu bar icon is the Sumline "i" as a template symbol, so it follows the menu bar's light or dark look. VoiceOver names it "Sumline" instead of the image file name. Menu bar actions bring the open window forward instead of opening a new empty one.
- The inspector's variable highlight is a small rounded chip around each use instead of a full-height block.
- Use a rounded green highlight for selected text in the editor, with colors for light, dark and increased contrast.
- Warm ivory and clay theme with serif headings; system sidebar and toolbar with Liquid Glass; plainer interface copy (2026-11-03).
- Precise engine error messages, and lines that depend on a broken variable point at the line that broke (2026-11-03).
- Obvious fixes work without AI and replace the broken line (2026-11-03).

### Fixed
- Sidebar icon choices show and announce readable names such as "Credit Card" instead of symbol names such as "creditcard".
- Sidebar and document toolbar controls keep their position when the panels open and close.
- The active editor line rounds only at the left, and the text selection is centered on the glyphs.
- In light mode, a SumTools tile you press now shows a dark accent border instead of a faint lime one.
- In light mode, the ring around the selected template in the gallery now uses the dark accent, so you can see which template is selected.
- The "modified" time in the notes sidebar now updates every minute instead of staying at "now".
- In a narrow inspector, a long line in "Used in" or "In this note" now shortens its name or source text instead of cutting the value.
- In a narrow inspector, a long total in the SumTools proposal receipt now keeps its value and shortens the label instead.
- With a large editor text size, the results column widens so the total is no longer cut short ("4,700.9…").
- VoiceOver names the completion list "Suggestions", and each name in it is a button that can be pressed to insert it.
- In the completion list, VoiceOver now reads the selected name when you move with the arrows or the list narrows, and the selected row uses the editor selection color, so the typed part stays readable in dark mode.
- The explanation sheet now closes with Escape, its Done button matches the other sheets, VoiceOver reads its header as a heading, and the "In words" box has a visible border.
- VoiceOver reads each step of the explanation sheet as one text, and the result step now includes its value.
- The extracted receipt shows a unit price as "@ 1.50 EUR" when the line total is missing, so it is no longer read as the total, and the paper keeps a border when Increase Contrast is on.
- Skip hidden Markdown markers when moving the caret. Backspace at the start of a heading now removes its formatting and preserves the line break.
- Keep the editor usable when the notes window is resized, and show long titles and their captions in the right order.
- Keep the template preview and creation action in sync with search and categories. Adapt the gallery to narrow windows and keep keyboard navigation in view. Show receipt results for calculations that refer to template fields directly.
- Keep note titles and totals readable in the compact sidebar.
- VoiceOver now names the Notes and New Calculation buttons in the toolbar; they had no label after the icon redesign.
- The release zip no longer breaks the app's signature when unpacked with `unzip` or other archivers (2026-12-02).
- The clipboard Explain fallback message was in Italian; it is now in English (2026-12-02).

## Initial version — 2026-11-02

- Multiline calculation editor with aligned results, variables, percentages, `sum`/`avg` blocks, comments and labels.
- Units, ECB exchange rates with cache and stale markers, dates and time zones, math functions and scales.
- Local notes with search, rename, duplicate and delete; `.sumline` files; `.numi` and text import.
- Light and dark themes, keyboard shortcuts, menu bar extra, global hotkey.
- Optional on-device AI (Apple Intelligence) for fixes, explanations and receipt import, always reviewed before changing a note.
