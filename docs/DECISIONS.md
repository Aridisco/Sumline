# Decision log

Significant technical and product decisions. Earlier entries are reconstructed from the PRD, planning notes and Git history. New entries go at the end with the next number. Status: Accepted, Proposed, Superseded, Rejected.

### D-001 · Independent implementation of the notepad-calculator model
- **Date:** 2026-09-14 · **Status:** Accepted
- **Context:** The interaction model comes from Numi.
- **Alternatives:** Port the open-source Numi CLI engine; WebView/JavaScript prototype.
- **Rationale:** Own name, icon, palette and code avoid confusion and licensing risk; the model itself is a widespread idea.

### D-002 · Native Swift parser, testable without UI
- **Date:** 2026-09-14 · **Status:** Accepted
- **Context:** Needs units, dates, natural operators and precise diagnostics.
- **Alternatives:** CLI port, JavaScript, regex/`NSExpression`.
- **Rationale:** Control, safety, performance and unit tests; regex cannot handle units and dates. The engine lives in `Sumline/Core` in the app target (not a separate Swift package, as the PRD suggested).

### D-003 · Deterministic engine is the only source of numbers
- **Date:** 2026-09-14, reaffirmed 2026-11-02 · **Status:** Accepted
- **Context:** On-device AI was added for fixes, explanations and edits.
- **Alternatives:** Let the model compute results.
- **Rationale:** Model output is not reliable. Every AI line is re-evaluated by the engine, shown for review, and accepted only if it evaluates without errors. Obvious fixes are local, with no model.

### D-004 · Name "Sumline"
- **Date:** 2026-11-02 · **Status:** Accepted
- **Context:** Internal names `Numi`/`Numa` could not ship.
- **Rationale:** Distributable, independent name. Old history with former names stays in local `archive/*` branches that are never pushed.

### D-005 · Notes in one JSON file in Application Support
- **Date:** 2026-11-02 · **Status:** Accepted (revisit with folders/trash/versions)
- **Context:** Notes were re-encoded into `UserDefaults` on every keystroke, errors ignored.
- **Alternatives:** One `.sumline` file per note as source of truth (PRD suggestion); SwiftData.
- **Rationale:** Smallest reliable fix: debounced atomic writes, recovery of unreadable files.

### D-006 · Number syntax independent of locale
- **Date:** 2026-11-02, confirmed 2026-11-05 · **Status:** Accepted
- **Rationale:** `.` is decimal; `,` is a thousands separator only before three digits. Output follows the system locale. No separator preference.

### D-007 · ECB rates with cache and visible staleness
- **Date:** 2026-11-02 · **Status:** Accepted
- **Rationale:** Rates are timestamped and cached; old or fallback rates show `≈`. Never invent a rate when offline.

### D-008 · English-only interface with String Catalog
- **Date:** 2026-11-03 · **Status:** Accepted
- **Context:** UI mixed Italian and English.
- **Rationale:** One base language; localization possible later.

### D-009 · Warm ivory/clay visual identity, system fonts only
- **Date:** 2026-11-03 · **Status:** Accepted
- **Alternatives:** Bundled open-source fonts (Source Serif, Inter).
- **Rationale:** Differentiates from Numi; New York + SF Pro scale with the system and add no files or licenses. Result color darkened in light mode for WCAG contrast.

### D-010 · System sidebar and toolbar with Liquid Glass
- **Date:** 2026-11-03 · **Status:** Accepted
- **Rationale:** Native behavior, keyboard navigation and glass for free; sidebar starts closed so the note is the focus.

### D-011 · Compound units with any combination
- **Date:** 2026-11-03 · **Status:** Accepted
- **Context:** `450 km * 0.08 EUR` errored.
- **Alternatives:** Only a better error message.
- **Rationale:** `UnitExpression` (unit → exponent) makes `EUR/km`, `m²`, `km/h` work. Currency × other quantity is flagged as suspicious and the AI proposes the likely `/`.

### D-012 · SumTools on the whole note
- **Date:** 2026-11-03 · **Status:** Accepted
- **Rationale:** Writing Tools–style popover (⌘J); preview in place, Tab applies as one undoable change, Esc discards. Tidy Up must not change existing results.

### D-013 · Per-letter wave with Core Animation, Metal shader removed
- **Date:** 2026-11-03 · **Status:** Accepted (supersedes the line-wide Metal wave)
- **Rationale:** The shader knew only line rectangles; Core Animation with one layer per glyph animates just the changed characters.

### D-014 · Crypto via CoinGecko, only on demand
- **Date:** 2026-11-04 · **Status:** Accepted
- **Rationale:** Free API, fixed list of ten coins, at most one request every 5 minutes, only while a note names a coin; request never contains note content.

### D-015 · Templates with name-only placeholders
- **Date:** 2026-11-05 · **Status:** Accepted
- **Rationale:** `{{Amount}}` with no type or default keeps the format simple; "Create" stays disabled until every field is filled; each built-in template has a filled example for previews and tests.

### D-016 · Completion list and ghost text are exclusive
- **Date:** 2026-11-05 · **Status:** Accepted
- **Rationale:** Tab and → must have one meaning at a time; nothing is preselected so Return never silently changes `sin` to `sinh`.

### D-017 · No paid Apple Developer program for now
- **Date:** 2026-11-04 · **Status:** Accepted
- **Consequences:** Ad-hoc signed releases (users must right-click › Open), no notarization, no iCloud sync, App Group/widget feasibility unverified.

### D-018 · Agent collaboration through repository docs
- **Date:** 2026-11-24 · **Status:** Accepted
- **Context:** Claude Code and Codex work on the same repository via Tutti.
- **Rationale:** `AGENTS.md` is canonical; tasks, status, logs and handoffs live under `docs/` so both agents share the same memory regardless of tool.

### D-019 · Open questions of the "high value" plan, answered from code
- **Date:** 2026-12-04 · **Status:** Accepted (records current behavior; the maintainer can reopen any point)
- **Context:** The plan for subtotals, exports, user functions and templates (maintainer's private planning repository, not in this repo) left four questions open. SUM-009 checked each against code and tests on `main` at `4d608b8`.
- **Answers:**
  - `total` without `subtotal`: same as `sum`, the block since the last blank line (`CalculatorEngine.evaluateExpression`; test `totalWithoutSubtotals`). With subtotals above, `total` adds the subtotals and resets them.
  - Markdown export format: each `#` heading kept as a Markdown heading (`#Food` → `# Food`, at most level 6); every other run of lines becomes a two-column `Expression | Result` table, the expression in inline code, `|` escaped; blank lines end a table (`NoteExport.markdown`; test `markdown`).
  - Multi-argument functions: any number of distinct parameters, `name(a, b) = body`; the comma needs a space after it, because `3,5` is a decimal comma, so `f(3,4)` reads as one argument `3.4` (`UserFunction.definition`, `Tokenizer.isArgumentComma`; test `noteFunctions`).
  - Note vs global precedence: a definition in the note replaces a global one with the same name for the lines below it; lines above still use the global one. Reserved names are rejected in notes and skipped in the library (`CalculatorEngine.evaluate`; tests `noteFunctionWinsOverGlobal`, `libraryIgnoresReserved`).
- **Templates:** all 13 built-ins evaluate their examples without errors (test `builtInsEvaluate`, run in CI).
- **Consequences:** `docs/Syntax.md` already describes all four behaviors; no code change. One gap found in the Markdown export is tracked as A-009.
