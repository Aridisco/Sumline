# Handoff protocol

## Latest updates

- Claude: [CLAUDE_LOG.md](CLAUDE_LOG.md) — 2026-11-24, initialization.
- Codex: [CODEX_LOG.md](CODEX_LOG.md) — no entries yet.

## When handing off

Add an entry to your own log with:

```
## YYYY-MM-DD · SUM-### · <short title>
- Branch / worktree / commit:
- What changed (files):
- Tests run and results (command, pass/fail counts):
- Not done or not verified:
- Open questions / decisions needed:
- Next owner and requested action: (review, fix, approve)
```

Then mention the other agent in Tutti with Big @, linking the log entry and the task. Do not rely on the other agent having seen your conversation.

## When receiving

1. Read the entry and the task; check out the branch or worktree.
2. Verify claims yourself (build, tests, diff) before acting on them.
3. Reply in your own log; Claude updates `TASKS.md` status.

## Rules

- One owner per task at a time; ownership changes only through a handoff entry.
- Never edit files owned by an in-progress task of the other agent without agreeing first.
- Central files (`TASKS.md`, `STATUS.md`) are edited by Claude only; Codex proposes changes in its log.
- Disagreements after three review cycles go to the maintainer.
- Nothing is merged, pushed or released without the maintainer's explicit approval.

## Redesign Colonna: String Catalog changes

- 2026-12-08, iteration 27: `Localizable.xcstrings` gains "Suggestions" (completion panel accessibility label).
- 2026-12-08, iteration 29: `Localizable.xcstrings` gains "Done", "In words:", "Line %lld · %@" and "Result" for the redesigned explanation sheet; the unused "Explanation" key is removed. `project.pbxproj` is unchanged.
- 2026-12-09, iteration 50: `Localizable.xcstrings` gains the Settings section titles "Apple Intelligence", "Display", "Launch" and "Motion"; the replaced "Inline suggestions" and "Window" keys are removed. `project.pbxproj` is unchanged.
- 2026-12-09, iteration 52: `Localizable.xcstrings` gains "Lime" (SumTools effect) and the two function-library problems "Line %lld: %@" and "Line %lld isn’t a definition like f(x) = …". Open decision for the maintainer: `AccentColor.colorset` uses the dark olive `#556004` in dark mode too, so accent-tinted system text (the selected Settings tab) is about 2:1 on dark; a lighter dark-mode accent would fix it but changes every tinted system control (white text on default buttons would drop below 4.5:1), so it is not changed.
- 2026-12-09, iteration 53: new asset `MenuBarSymbol.imageset` (template SVG of the logo "i", 18 pt, path from the brand kit `small-16-one-color`) replaces the SF Symbol `character.cursor.ibeam` in the `MenuBarExtra`. `Localizable.xcstrings` and `project.pbxproj` are unchanged. `testScreenshotMenuBar` launches with `-menuBarIcon YES` because the Mac's own defaults had the icon off.
- 2026-12-09, iteration 54: `MenuBarExtra` now uses the `label:` initializer with `Image("MenuBarSymbol").accessibilityLabel("Sumline")`; the title-and-image initializer gave the status item the AXTitle "MenuBarSymbol". New `testAccessibilityMenuBar` (title, four enabled actions, XCUI audit). `Localizable.xcstrings` gains no key ("Sumline" was already the title).
- 2026-12-09, iteration 56: fixed the ui-reviewer findings on the menu bar extra. Blocking: `SumlineMenuBarActions.perform` always called `openWindow(id: "main")`, so each action opened a second window (reproduced: `testAccessibilityMenuBar` counted 2 main windows). The reuse logic from the global hotkey is now the shared `showMainWindow(_:)` in `ContentView.swift`, used by both. Removed the unused `systemImage:` on the menu buttons; "Sumline" is marked `shouldTranslate: false` in `Localizable.xcstrings`.
