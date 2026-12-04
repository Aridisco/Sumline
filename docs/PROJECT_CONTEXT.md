# Project context

Recovered on 2026-11-24 from this repository, its Git history, the maintainer's private planning repository (requirements, plans, UI audit) and environment configuration. Previous chat conversations were **not** available; anything only discussed there is missing.

## Vision

A notepad calculator that keeps reasoning visible: labels, variables and steps live in one document and update when an input changes. Sumline should become a reliable, polished, distinctly native macOS app with its own identity and a genuine user community. App quality always comes before adoption metrics.

## Audience

- Professionals doing estimates, quotes and percentages.
- Developers and designers working with units, sizes, bases and times.
- Students and technical users who want to see the steps.
- Mac users who want a quick, keyboard-first calculator.

## History

| Date | Milestone |
|---|---|
| 2026-09-14 | Requirements and research written (`docs/PRD.md`, Italian, historical). Working name referenced Numi; distribution must use an independent name and assets. |
| 2026-11-02 | Engine fixes against the PRD acceptance note; JSON notes; ECB rates; Settings; app renamed **Sumline**; repository squashed to one clean commit, MIT license, privacy manifest, CI. Earlier history kept only in local `archive/*` branches. |
| 2026-11-03 | UI audit, warm ivory/clay redesign, precise errors, Liquid Glass sidebar, compound units, SumTools, new icon, number bases. |
| 2026-11-04 | Wiki-parity features (bitwise, SI prefixes, all ECB currencies, crypto); first push to GitHub (`Aridisco/Sumline`). |
| 2026-11-05 – 11-09 | Subtotal, exports, user functions, templates; editor syntax colors and completion list. Pushed to `origin/main` on 2026-11-24 together with the agent docs (`d456fb4`). |

The app was built with Claude Code from a PRD. No Numi source code or graphical assets were intentionally reused.

## Existing functionality (summary)

Line-by-line evaluation with variables, percentages, blocks (`sum`, `total`, `avg`, `subtotal`, `prev`); compound units with SI prefixes; all ECB currencies and ten crypto coins with stale markers; dates, time zones, bases, bitwise, math and user functions; local notes with search, import/export (`.sumline`, `.numi`, Markdown, PDF, print); templates; syntax colors and completion; optional on-device AI (fixes, explanations, SumTools, receipts, title and tags), always validated by the engine. Full syntax: [Syntax.md](Syntax.md).

## Maintainer preferences

- Decisions are made by the maintainer, usually through short multiple-choice questions; agents list small choices they made as "to confirm".
- Plans record decisions in tables, "what already exists", phases, verification and open questions, plus suggested model, effort and skills.
- Minimal, focused changes; no AI-sounding copy; English UI only.
- Verify before claiming: say "not verified" rather than guess.
- Conversation in Italian; code and technical docs in English.

## Out of scope (for now)

iCloud sync (no paid Apple Developer account), App Intents/Shortcuts, Alfred integration, JavaScript plugins, notarized releases (no Developer ID certificate).
