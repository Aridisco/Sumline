# Design system

Documents the design as implemented in `Sumline/UI/SumlineAppearance.swift`. Colors, type and shape were aligned with the "Colonna" redesign on 2026-12-17; the other sections still describe the design of 2026-11-03 where the code has not been re-read. This is a description, not a redesign.

## Principles

- Native macOS first: system sidebar, toolbar, menus, Settings, Liquid Glass where the system provides it.
- Warm and editorial, not terminal-like.
- The document is the center; results sit quietly beside each line.
- Restraint: one SF Symbol per concept, no decorative symbols in text, plain copy.
- Accessibility is part of the design, not an afterthought.

## Color tokens

The "Colonna" palette. All colors are defined in `Sumline/UI/SumlineAppearance.swift`, in three levels (brand, interface roles, syntax); no hard-coded colors elsewhere. Each role is a `Tone` with light and dark values and, where needed, Increase Contrast values (`contrastLight`, `contrastDark`); a missing contrast value falls back to the plain one.

### Brand

| Name | Value | Use |
|---|---|---|
| `lime` | `#C3EC2F` | Signal color: totals, the active line, focus on dark grounds; also `selection` |
| `limeLight` | `#9EC200` | Logo dash and small marks on light grounds. Never text (2.06:1 on white) |
| `graphite` | `#1B1E1B` | Ink on light grounds, app icon |
| `night` | `#0F100E` | Editor ground in dark mode |
| `paper` | `#F3F3F1` | Receipt paper (template gallery, note receipt); always light, drawn with the light roles |

### Interface roles

| Token | Light | Dark | Light, Increase Contrast | Dark, Increase Contrast | Use |
|---|---|---|---|---|---|
| `canvas` | `#FFFFFF` | `#0F100E` | — | `#000000` | Window and editor ground |
| `sidebar` | `#FAFBF8` | `#1B1C1A` | `#F3F3F1` | — | Sidebar and inspector ground |
| `ink` | `#1B1E1B` | `#F3F3F1` | `#000000` | `#FFFFFF` | Primary text, numbers, results |
| `inkSecondary` | `#555653` | `#A1A2A0` | `#3D3E3B` | `#C2C6C2` | Secondary text, labels, operators |
| `inkTertiary` | `#6B6C69` | `#8A8B88` | `#45463F` | `#B0B2AE` | Comments, quiet captions |
| `hairline` | `#E6E6E4` | `#2B2C29` | `#8A8B88` | `#A1A2A0` | Borders and dividers |
| `accent` | `#556004` | `#C3EC2F` | `#3F4700` | — | Accent text and icons; also `preview` (SumTools text shown but not applied) |
| `cursor` | `#1B1E1B` | `#C3EC2F` | `#000000` | — | Caret |
| `mark` | `#9EC200` | `#C3EC2F` | — | — | Small marks, switches |
| `error` | `#B3261E` | `#FF8A80` | `#8C1D18` | `#FFB4AB` | Error icon and text |
| `warning` | `#8A5A00` | `#F2C14E` | `#6B4500` | `#F7D27A` | Warnings |
| `editorSelectionFill` | `#EAF2CD` | `#252B14` | `#DCE9AE` | `#344219` | Selected text ground in the editor |
| `editorSelectionInk` | `#4A5404` | `#DEFA9E` | `#314000` | `#F0FFBA` | Selected text in the editor |

`result` is `ink`. Selected sidebar rows, hover, menu highlight and manual highlights use further tones and alphas defined next to these in `SumlineAppearance`.

### Syntax

| Role | Light | Dark | Light, Increase Contrast | Dark, Increase Contrast |
|---|---|---|---|---|
| number | `ink` | | | |
| unit | `#22625C` | `#7FC8C0` | `#174A45` | `#A6E0D9` |
| variable (also medium weight) | `#4A5404` | `#DDFA9E` | `#3A4200` | `#E7F5B0` |
| function | `#5546B0` | `#B9B2F0` | `#3F3290` | `#D4CFF7` |
| label, operator | `inkSecondary` | | | |
| comment | `inkTertiary` | | | |
| inline suggestion (`ghost`) | `#8A8B88` | `#6A6B68` | `#6B6C69` | `#8A8B88` |

Every text role holds WCAG AA (≥ 4.5:1) on `canvas` and `sidebar`, and ≥ 7:1 with Increase Contrast; `AppearanceTests` measures these pairs. The inline suggestion stays between 3:1 and 4.5:1 on purpose, because it is not part of the note yet. Variables differ by weight as well as hue, so they never rely on color alone.

### Sidebar colors

Fifteen colors a note or folder can take, in picker order: lime, green, teal, sky, blue, indigo, violet, magenta, pink, rose, orange, amber, sand, brown, slate. Their names are stored in `notes.json` and never change; every tone holds AA as text on both grounds. Values are in `SumlineAppearance.sidebarTints`.

## Typography

- Editor, results and inspector values: Spline Sans Mono, bundled under the OFL (`Fonts/SplineSansMono-OFL.txt`), weights regular 400, medium 500, semibold 600. If the font cannot be registered, the system monospaced font is used.
- Note title (a `#` first line): 26 pt semibold at the default 15 pt text, scaling with it. Section headings: the editor size, semibold.
- Line rhythm: every editor line is 32 pt tall at 15 pt text, and scales with the editor size.
- Controls, menus, settings: system fonts and defaults.
- Editor size is set in Settings (10–24 pt).

## Shape

Corner radii (`SumlineAppearance.Radius`): small 4 pt (key caps, receipt paper, smallest chips), medium 8 pt (buttons, fields, rows, tiles), large 12 pt (panels and popups). A rounded element inset in another keeps the corners concentric: outer radius = inner radius + padding.

## Layout and components

- `NavigationSplitView`, sidebar closed at launch, opened with the toolbar button or ⌃⌘S.
- Toolbar: New Calculation, More (…), SumTools, AI activity indicator.
- Editor on the left, result column on the right aligned to each line; full error text in a bar below the editor for the line under the cursor.
- Sheets for proposals, explanations, receipts; SumTools as a glass popover from the toolbar.
- Template gallery as a sheet with system sidebar of categories, per-template icons and field chips.
- Completion list as a glass popup; Tab or Return accepts, Esc dismisses, nothing preselected.

## Icons

SF Symbols with system scale and weight. Examples: new note `square.and.pencil`, more `ellipsis`, explain `text.magnifyingglass`, error `exclamationmark.triangle`, copy `doc.on.doc`, title and tags `tag`. No `sparkles`.

## Motion

- Results roll with `numericText` when values change; new results fade in.
- Light symbol bounces on copy and on new note.
- Error-line background fades in and out; inline suggestions fade in (~150 ms).
- SumTools apply: per-letter wave along a diagonal, three speeds, two styles (Lime, Multicolor).
- Reduce Motion: fades only. An "Animations" setting turns effects off.

## Accessibility requirements

- VoiceOver labels "Result: …" and "Error: …" on result rows; note actions exposed as accessibility actions and menu items.
- Every action reachable from the keyboard and the menu bar.
- Errors shown by shape (triangle) and text, never by color alone.
- Text colors ≥ 4.5:1 on their backgrounds in both modes.
- Not yet verified manually: VoiceOver walkthrough, Increase Contrast, Reduce Motion, 24 pt editor, 100+ line notes (see AUDIT).

## Copy

English only, short and direct, no "AI slop" ("Sumline Assistant", "Verified result" were removed). Errors say what to fix: "Missing a number after +."
