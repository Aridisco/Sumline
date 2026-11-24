# Design system

Documents the existing design as implemented in `Sumline/UI/SumlineAppearance.swift` and the redesign decisions of 2026-11-03. This is a description, not a redesign.

## Principles

- Native macOS first: system sidebar, toolbar, menus, Settings, Liquid Glass where the system provides it.
- Warm and editorial, not terminal-like.
- The document is the center; results sit quietly beside each line.
- Restraint: one SF Symbol per concept, no decorative symbols in text, plain copy.
- Accessibility is part of the design, not an afterthought.

## Color tokens

All defined in `SumlineAppearance` with light/dark variants (and Increase Contrast variants for syntax colors). No hard-coded colors elsewhere.

| Token | Light | Dark | Use |
|---|---|---|---|
| `canvas` | `#FAF9F5` | `#1F1E1D` | Window and editor background |
| `sidebar` | `#F0EEE6` | `#262624` | Blocks inside dialogs (the system sidebar uses glass) |
| `ink` | `#141413` | `#FAF9F5` | Primary text |
| `inkSecondary` | `#6B6A64` | `#B0AEA5` | Previews, dates, secondary text |
| `hairline` | `#E8E6DC` | `#3A3936` | Borders and dividers |
| `accent` | `#C15F3C` | `#D97757` | AccentColor, caret, primary buttons |
| `result` | `#A9502F` | `#E08A6D` | Results (darker clay in light mode for contrast) |
| `error` | `#B53B2E` | `#E5786B` | Error icon and text |
| `preview` | `#5E7046` | `#9BAF7E` | SumTools text shown but not applied |

Syntax colors (≥ 4.5:1, 7:1 with Increase Contrast): number (sky), unit (cactus), variable (fig), function (kraft), label/comment (muted). Exact values are in `SumlineAppearance`.

The palette takes its warmth from Anthropic's public palette; no logos, names or assets are used.

## Typography

- System fonts only (nothing bundled).
- Editor and results: SF Pro with monospaced digits (`monospacedDigitSystemFont`).
- `#` heading lines, note titles, sheet titles: New York (system serif), semibold; editor headings at 1.3× the editor size.
- Controls, menus, settings: system defaults.
- Editor size is set in Settings (10–24 pt); headings scale with it.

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
- SumTools apply: per-letter wave along a diagonal, three speeds, two styles (Terracotta, Multicolor).
- Reduce Motion: fades only. An "Animations" setting turns effects off.

## Accessibility requirements

- VoiceOver labels "Result: …" and "Error: …" on result rows; note actions exposed as accessibility actions and menu items.
- Every action reachable from the keyboard and the menu bar.
- Errors shown by shape (triangle) and text, never by color alone.
- Text colors ≥ 4.5:1 on their backgrounds in both modes.
- Not yet verified manually: VoiceOver walkthrough, Increase Contrast, Reduce Motion, 24 pt editor, 100+ line notes (see AUDIT).

## Copy

English only, short and direct, no "AI slop" ("Sumline Assistant", "Verified result" were removed). Errors say what to fix: "Missing a number after +."
