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
- **Consequences:** Ad-hoc signed releases (users must allow the first launch in Privacy & Security › Open Anyway; Control-click › Open no longer works since macOS 15), no notarization, no iCloud sync, App Group/widget feasibility unverified.

### D-018 · Agent collaboration through repository docs
- **Date:** 2026-11-24 · **Status:** Accepted
- **Context:** Claude Code and Codex work on the same repository via Tutti.
- **Rationale:** `AGENTS.md` is canonical; tasks, status, logs and handoffs live under `docs/` so both agents share the same memory regardless of tool.

### D-019 · Behavior of subtotal, exports and user functions (closes the "high value" plan)
- **Date:** 2026-12-02 · **Status:** Accepted (recorded from code; behavior shipped in `7d98bd0` on 2026-11-05)
- **Context:** The 2026-11-05 plan left four open questions. SUM-009 answered each from code and tests.
- **Decisions:**
  - `total` without any `subtotal` above it sums the block, exactly like `sum`. With subtotals, it sums the subtotals (`CalculatorEngine.swift:139-145`; tests `totalWithoutSubtotals`, `subtotalsAndTotal`).
  - Markdown export keeps `#` headings as headings and turns the lines under each into an `Expression | Result` table; `|` is escaped; lines without a result get an empty cell (`NoteExport.markdown`; test `markdown`).
  - User functions take any number of arguments, see variables defined above the call, can call other functions, but not themselves; wrong arity is an error (`UserFunction.swift`; tests `noteFunctions`, `functionErrors`).
  - A note's definition overrides a global one with the same name from its line downward; above it, and in every other note, the global one applies. Global definitions with reserved names are ignored (`CalculatorEngine.swift:19,41`; tests `noteFunctionWinsOverGlobal`, `libraryIgnoresReserved`).
- **Consequences:** All four are documented in `docs/Syntax.md` and covered by unit tests. The 13 built-in templates are checked by `builtInsEvaluate`.
- **Open for the maintainer:** non-calculation lines (plain words, comments) become table rows with an empty Result in the Markdown export. Keep, or export them as plain paragraphs?
