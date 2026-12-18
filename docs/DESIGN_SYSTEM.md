# Design system

Describes the "Colonna" identity as implemented in `Sumline/UI/SumlineAppearance.swift` and the components in `Sumline/UI`. The code is the source of truth: when this file and the code disagree, the code wins and this file is wrong. The visual boards (R01–R16 and S1–S4 in the maintainer's design canvas) decide anything the code does not yet do.

## Principles

- The document is the center; results sit quietly beside each line, in ink. Lime is a signal, not a theme: totals, the active line, the caret on dark grounds, and the one AI door (SumTools).
- A single dash is the mark: the logo's bar, the active line's margin dash, the bar inside an active icon.
- Restraint: plain copy, one icon per concept, no decorative symbols in text.
- Accessibility is part of the design: every text role meets WCAG AA in all four modes, nothing relies on color alone, Reduce Motion and Increase Contrast are honored.
- Native where it helps (window, toolbar, sheets, Settings window), Sumline's own where the boards ask for it (sidebar rows, context menus, SumTools panel, Settings controls). Inside a Sumline surface, use Sumline's components, not the standard macOS controls.

## Color

Everything goes through `SumlineAppearance`; no view hard-codes a color. A `Tone` holds one value for each of four modes: light, dark, and each with Increased Contrast. Where a tone gives no Increased Contrast value, the plain value is used. Alpha is applied at the use site (for example `selection.opacity(0.14)`), except for the few tokens that carry their own alpha (manual highlight, sidebar row states).

### Brand

| Token | Value | Use |
|---|---|---|
| `lime` | `#C3EC2F` | The signal color on dark grounds. |
| `limeLight` | `#9EC200` | The logo's dash and small marks on light grounds. Never text (2.06:1 on white). |
| `graphite` | `#1B1E1B` | Ink on light grounds; label on a lime fill. |
| `night` | `#0F100E` | The editor ground in dark mode. |
| `paperTone` | `#F3F3F1` | Receipt paper (template gallery, note receipt): always light, in both appearances. `paperField` is `#FFFFFF`. |

### Interface roles

| Token | Light | Dark | Increased Contrast, light | Increased Contrast, dark | Use |
|---|---|---|---|---|---|
| `canvas` | `#FFFFFF` | `#0F100E` | `#FFFFFF` | `#000000` | Window and editor ground. |
| `sidebar` | `#FAFBF8` | `#1B1C1A` | `#F3F3F1` | `#1B1C1A` | Sidebar, inspector, active line, panels. |
| `ink` | `#1B1E1B` | `#F3F3F1` | `#000000` | `#FFFFFF` | Primary text. `result` is the same: results are ink. |
| `inkSecondary` | `#555653` | `#A1A2A0` | `#3D3E3B` | `#C2C6C2` | Operators, labels, secondary text. |
| `inkTertiary` | `#6B6C69` | `#8A8B88` | `#45463F` | `#B0B2AE` | Comments and the quietest labels. |
| `hairline` | `#E6E6E4` | `#2B2C29` | `#8A8B88` | `#A1A2A0` | Borders and rules. |
| `accent` | `#556004` | `#C3EC2F` | `#3F4700` | `#C3EC2F` | Lime as text or icon: a dark lime on light grounds, where the full lime would vanish. Totals, the SumTools preview, the chosen tile. |
| `cursor` | `#1B1E1B` | `#C3EC2F` | `#000000` | `#C3EC2F` | The caret. |
| `mark` | `#9EC200` | `#C3EC2F` | `#9EC200` | `#C3EC2F` | The dash on the active line and totals; lime fills (Apply, Keep, new lines in review). |
| `selection` | `#C3EC2F` | `#C3EC2F` | | | A fill, always with low opacity (about 10 to 16%). |
| `error` | `#B3261E` | `#FF8A80` | `#8C1D18` | `#FFB4AB` | Error text, marks and removed lines. Always with a shape or text as well. |
| `warning` | `#8A5A00` | `#F2C14E` | `#6B4500` | `#F7D27A` | Stale rates and other soft warnings. |
| `editorSelectionFill` / `editorSelectionInk` | `#EAF2CD` / `#4A5404` | `#252B14` / `#DEFA9E` | `#DCE9AE` / `#314000` | `#344219` / `#F0FFBA` | The editor's own text selection. |

Other role tokens, all defined in `SumlineAppearance`:

- **Manual highlight (⇧⌘H) and the inspected variable:** a lime chip, 12% fill with a 45% outline in dark (20% and 70% in light), 16% fill for the inspected variable.
- **Notes sidebar rows (R12):** `rowSelected*` (a lime wash with a lime outline in dark, a solid graphite row with light text in light) and `rowHover` (5%).
- **Context menus (R14, R15):** `menuHighlight`, `menuHighlightInk`, `menuDestructiveInk`.
- **Sidebar tints:** 15 named colors for notes and folders (`sidebarTints`); the names are stored in `notes.json` and never change. Each holds AA as text on both grounds.

### Syntax

| Role | Light | Dark | Increased Contrast, light | Increased Contrast, dark |
|---|---|---|---|---|
| Number | `ink` | `ink` | | |
| Unit (`unitTone`) | `#22625C` | `#7FC8C0` | `#174A45` | `#A6E0D9` |
| Variable (`variableTone`) | `#4A5404` | `#DDFA9E` | `#3A4200` | `#E7F5B0` |
| Function (`functionTone`) | `#5546B0` | `#B9B2F0` | `#3F3290` | `#D4CFF7` |
| Operator, label | `inkSecondary` | | | |
| Comment | `inkTertiary` | | | |
| Ghost suggestion (`ghostTone`) | `#8A8B88` | `#6A6B68` | `#6B6C69` | `#8A8B88` |

Variables also differ by weight (`variableWeight`, medium), so they never rely on hue alone. The ghost suggestion is deliberately between 3:1 and 4.5:1: it is not part of the note yet.

### Contrast

Every text role keeps at least 4.5:1 on `canvas` and `sidebar`, and 7:1 with Increased Contrast. `AppearanceTests` measures these pairs for the text roles, the 15 sidebar tints, the editor selection and the receipt paper. Increased Contrast cannot be switched on from a test, so the tones are measured directly; in the app, `-simulateIncreasedContrast YES` (Debug) previews it.

## Shape

`SumlineAppearance.Radius`: `small` 4 (key caps, receipt paper, the smallest chips), `medium` 8 (buttons, fields, rows, tiles), `large` 12 (panels and popups that hold medium elements). A rounded element inset in a rounded one is concentric: outer radius = inner radius + the padding between them (8 in 12, 4 in 8), where the padding is smaller than the outer radius. Capsules (the dash, the inspector button) are shapes, not radii. The 22 pt chips of SumTools (Keep, Drop, Fix) use 6, as on the boards.

## Typography

- **Editor, results, inspector values, key caps:** Spline Sans Mono, bundled under the OFL (`Fonts/SplineSansMono-OFL.txt`), through `SumlineAppearance.editorFont(size:weight:)`. Weights 400, 500, 600. If the file cannot be registered, the system monospaced font is used.
- **Rhythm:** every line is 32 pt tall at the default 15 pt text and scales with the editor size (`editorLineHeight(for:)`).
- **Title:** a `#` first line, 26 pt at 15 pt text, semibold (`titleFont(size:)`), with a caption line under it. **Sections:** later `#` lines in the editor size, semibold, after a lime `[n.0]` number (`sectionFont(size:)`; can be turned off in Settings).
- **Totals:** the editor size times 20/15, semibold, in `accent`. Units after a number are smaller and raised, in `inkSecondary`.
- **Controls, menus, sheets, Settings labels:** system fonts. No serif anywhere.
- The editor size is set in Settings (10 to 24 pt); the line rhythm, headings, totals and the results column scale with it.

## Layout

- `NavigationSplitView`: notes sidebar, editor with its results column, and an inspector on the right (⌥⌘I). The sidebar and the inspector together need room: when the window is too narrow, the one opened last wins.
- **Toolbar:** Notes, New Calculation, SumTools, More and the inspector button, all `SumlineToolbarButtonStyle` (36 pt, `large` radius, lime fill while on) with Sumline icons. The SumTools button carries a red count of broken lines.
- **Editor:** one line per calculation, results at the right, aligned to each line's real frame. The active line has a `sidebar` band rounded at the left and a lime dash in the margin. An error is underlined at the exact spot, its reason sits in the results column in place of the number, and an offer to fix it (below) sits on the active line. The caret line's full error text also shows in a bar under the editor.
- **Results column:** a click copies the value; the context menu has Copy Result and Explain.
- **Notes sidebar:** Sumline's own rows (R12), a search field of its own (also searches totals, such as `> 1,000 EUR`), folders, pinned notes, drag to reorder.
- **Template gallery:** a sheet with a categories column, small receipt tiles and a large receipt with the fields.
- **Settings:** a window with Sumline's own controls and a tab bar (`SettingsControls.swift`).

## Components

Use these before reaching for a standard control.

| Component | Where | What |
|---|---|---|
| `SumlinePrimaryButtonStyle`, `SumlineSecondaryButtonStyle` | Sheets | The one filled lime action; the hairline-outlined alternative. 34 pt. |
| `SumToolsChipStyle` | SumTools | 22 pt chips (11 pt text) and 28 pt (`large`, 12.5 pt). `filled` is lime, the default is `sidebar` with a hairline, `tinted` is a 14% lime wash with variable ink (the Fix chip). |
| `KeyCap`, `SumToolsKey` | Buttons and rows | A key in a hairline box, mono. Hidden from VoiceOver: the control's label says the action. |
| `SumlineToolbarButtonStyle`, `InspectorToggle` | Toolbar | See Layout. |
| `SumlineIcon` | Everywhere an icon is needed | A 24-grid asset from `Assets.xcassets` (`Icon*`, `SumTools`) with the logo's dash as its bar. When the control is active, the `…Bar` asset is overlaid in `mark`. Always hidden from VoiceOver; the control carries the label. |
| `SumlineContextMenu`, `.sumlineContextMenu { }` | Notes, folders, results, templates, editor | A borderless panel at the pointer: `SumlineMenuItem` rows with a `Menu*` icon, key and submenus; the highlighted row is lime on dark, graphite on light; destructive rows fill with `error`. The editor's menu is the system menu redrawn, so its items keep their own actions. |
| `SumToolsPanel` | SumTools | A panel anchored under the toolbar button: a field to ask in words, then the tools the note needs first. Counts come from the engine. |
| `SettingsSection`, `SettingsRow`, `SumlineToggleStyle`, `SumlineSegmented`, `SumlineStepper`, `SumlineSlider` | Settings | Sections numbered `[1.1]`, rows with an icon at the left, custom controls. |
| `CompletionPopup` | Editor | The completion list: Tab or Return accepts, Esc dismisses, nothing preselected; arrows choose. |

## SumTools

The one AI door. Everything the model proposes is checked by the engine and shown for review; nothing changes the note until the user applies it. Nothing in this section is a number the model made up.

- **Doors:** ⌘J or the toolbar button (opens the panel); the Fix chip on an error line, the error bar's Fix with SumTools button and the editor menu's Fix This Line, which are one action: that line alone, straight into review, with the "Suggested Fix" sheet only when neither the rules nor the model find a fix and the panel's error card if the job fails (S2 · A). The editor's right-click menu starts with Fix This Line (⌘↩, only on the line under the pointer when it is an error of its own and SumTools is idle) and SumTools… (⌘J, opens the panel), then a separator and the system items. All three Fix doors ask `isFixable`/`canFix` in `CalculatorDocumentView`.
- **Fix chip anchor (S2 · A):** the board sets the chip at `right: 150px` of the error row, which sits 6 px inside the window, so the chip ends 156 pt from the editor row's right edge whatever the message says. The app keeps that anchor and moves the chip left, never right, in two cases: when the message and its warning icon, plus 12 pt, would reach it (the board's message is 11 px and short; the app sets messages at 0.85 × the editor size with an icon, so most real messages are longer), and when the results column would be entered (a truncated message fills the column). At the board's 640 pt window with a message of about 125 pt or less the chip lands where the board has it (checked against a render of the board, 156 pt from the right edge, to the pixel). Rule in `fixChipDistance`.
- **Working:** the panel row says which line is being read; a lime band moves over that line; the editor stays readable but cannot be edited; Esc stops and leaves the note as it was.
- **Review, in the note:** removed lines struck through in `error`, new lines in lime, the change under review outlined; Keep and Drop beside it; a bar under the note counts the changes with the totals before and after, ‹ › (⌥↑ ⌥↓) walk them, Discard (Esc) and Apply all (Tab). With the inspector open, the same review is a receipt in its column.
- **Applied:** a lime wave runs over the changed lines (Lime or Multicolor, Short, Medium or Slow, or Off, in Settings; the stored value of Lime is `terracotta`), and a toast offers Undo for six seconds. One undo step for the whole change. With Reduce Motion: a fade.
- **Answers:** Explain is a card under the button; Title & Tags is a preview where the title lives.
- **When it can't:** a short card in the panel with the reason (nothing to fix, Tidy Up stopped, couldn't finish, stopped, the note changed); the note never changes.

## Icons

Sumline's own icons (`Icon*`, `Menu*`, `SumTools`, `MenuBarSymbol` in `Assets.xcassets`) on the 24 grid, with the logo's dash as the accent. SF Symbols only where there is no Sumline icon yet (the More menu and a few Settings rows). No `sparkles`.

## Motion

- Results roll with `numericText` when values change and fade in; errors fade in and out.
- The wave on Apply, the band while SumTools reads, the Settings tab switch and the sidebar bounce on a folder change are the only decorative motion.
- **Reduce Motion:** fades only, no band movement, no bounce. An "Animations" setting turns effects off.

## Accessibility requirements

- Every icon-only control has a label (`accessibilityLabel`); the icon and any key cap inside it are hidden. An unlabeled control fails the XCUI audit.
- VoiceOver reads results as "Result: …" and errors as "Error: …", with a hint on results ("Copies the result"). Note actions are exposed as accessibility actions and as menu items.
- Every action is reachable from the keyboard and the menu bar.
- Errors are shown by shape (marks, an underline) and text, never by color alone.
- Text meets the contrast table above in all four modes.
- Large editor text (24 pt) must not truncate a total.
- Verified by the XCUI accessibility audit in `SumlineScreenshotTests`. Not verified by ear: VoiceOver itself (see `AUDIT.md`).

## Copy

English only, short and direct, no "AI slop". Errors say what to fix: "Missing a number after +." Strings live in `Localizable.xcstrings`.
