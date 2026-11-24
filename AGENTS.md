# AGENTS.md

Canonical instructions for every coding agent working on Sumline (Claude Code, Codex, others). `CLAUDE.md` imports this file; agent-specific notes live there, not here.

## Project

Sumline is a native macOS notepad calculator in Swift and SwiftUI, MIT-licensed. You write calculations as plain text, one per line, and each result appears beside its line. It follows the "notepad calculator" idea popularized by Numi and Soulver but is an independent implementation with its own name, icon and visual identity.

Goal: a reliable, polished, differentiated open-source macOS app with a real user community. Quality of the app comes before visibility metrics.

## Required reading at session start

1. This file.
2. [docs/PROJECT_CONTEXT.md](docs/PROJECT_CONTEXT.md), [docs/STATUS.md](docs/STATUS.md), [docs/agents/TASKS.md](docs/agents/TASKS.md).
3. The other agent's latest entries in [docs/agents/CODEX_LOG.md](docs/agents/CODEX_LOG.md) or [docs/agents/CLAUDE_LOG.md](docs/agents/CLAUDE_LOG.md).
4. `git status`, current branch, `git log --oneline -10`, `git worktree list`.
5. Docs relevant to the task: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), [docs/DESIGN_SYSTEM.md](docs/DESIGN_SYSTEM.md), [docs/DECISIONS.md](docs/DECISIONS.md), [docs/AUDIT.md](docs/AUDIT.md), [docs/Syntax.md](docs/Syntax.md).
6. Check for conflicts with work in progress (task owners, open branches, other worktrees).

## Roles

| Who | Primary ownership |
|---|---|
| Human maintainer | Product owner; final technical and product decisions; approves merges, pushes, releases and visual changes |
| Claude Code | Architecture, UX and accessibility, security audits, documentation, independent code review; owns `docs/agents/TASKS.md` and `docs/STATUS.md` |
| Codex | Implementation, tests, performance, CI and release engineering |

Ownership is a default, not a wall: either agent may propose or challenge anything, but coordinates before editing the other's area.

## Stack and layout

- macOS 27+, Apple silicon. Xcode 27 (verified: Xcode 27.0, build 27A266a).
- Swift with `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` and approachable concurrency; Swift language mode 5.
- No third-party dependencies. Keep it that way unless the maintainer approves one.
- `Sumline/Core` engine (pure, no UI) · `Models` values and units · `Rates` ECB/CoinGecko · `Notes` storage and export · `Templates` · `AI` optional on-device AI · `UI` SwiftUI + AppKit editor bridge.
- `SumlineTests` (Swift Testing), `SumlineUITests` (XCTest). `docs/Syntax.md` is the public syntax reference.

## Build and test

Verified on 2026-11-24 (119 unit tests passed):

```bash
xcodebuild -project Sumline.xcodeproj -scheme Sumline -destination 'platform=macOS' \
  -only-testing:SumlineTests test \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=
```

- Full suite (unit + UI): drop `-only-testing`. UI tests drive the app on screen; run them only when nobody is using the Mac. Not yet re-verified.
- Use `-derivedDataPath` outside the repo (or the ignored `build/`) when several worktrees build at once.
- UI tests set `SUMLINE_UI_TESTING=1`: offline, temporary notes file. No test may touch real notes or call ECB/CoinGecko live.
- Release packaging: `scripts/release.sh` (ad-hoc signed zip unless `DEVELOPER_ID` is set).

## Coding standards

- Smallest change that fully solves the task. No speculative abstractions, options or dependencies.
- The deterministic engine is the only source of numbers. AI output is validated by the engine, shown for review, and never presented as a verified result.
- Colors and fonts only through `SumlineAppearance`. UI strings in English via `Localizable.xcstrings`. Plain, direct copy.
- Accessibility is required: VoiceOver labels, keyboard access, Increase Contrast, Reduce Motion, large fonts.
- New non-trivial logic gets a test. Syntax changes update `docs/Syntax.md`. Architecture changes update `docs/ARCHITECTURE.md`.
- Do not add new Swift concurrency warnings.

## Git and worktrees

- `main` is the integration branch. Work on `claude/<task-id>-<slug>` or `codex/<task-id>-<slug>` branches.
- Parallel code changes use separate worktrees (`git worktree add ../Sumline-<task-id> -b codex/<task-id>-<slug>`). Worktrees do not sync; rebase or merge explicitly.
- Small, reviewable commits, only when the maintainer has authorized committing. English commit messages, imperative mood.
- Never reset, discard, force-push or overwrite another agent's or the maintainer's changes.
- Never push `archive/*` branches (old history with former names). Push only with `git push origin <branch>`; never `--all` or `--mirror`.

## Collaboration protocol

- Every meaningful task has an ID in `docs/agents/TASKS.md` (`SUM-###`) and an owner before source files are edited.
- Do not edit files actively owned by the other agent without coordinating first.
- Only one agent edits a central file (`TASKS.md`, `STATUS.md`) at a time. Claude consolidates them; Codex reports through `CODEX_LOG.md` and handoff notes.
- After each meaningful task, append to your own log. Handoffs follow [docs/agents/HANDOFF.md](docs/agents/HANDOFF.md).
- In Tutti, use Big @ to reference the other agent's conversations, tasks and files. Do not assume every conversation is in your context; the repository docs are the shared memory.
- Never treat another agent's output as correct without checking it.

### Review workflow

1. Task spec with acceptance criteria. 2. Implementation on an isolated branch/worktree. 3. Automated and relevant manual tests. 4. Handoff to the reviewer. 5. Findings with evidence (`file:line`) and severity (blocking / non-blocking). 6. Fixes by the owner. 7. Reviewer verifies the fixes. 8. Human approval before merging into `main`.

At most three review/fix cycles per task; then escalate to the maintainer.

## Security and privacy

- Never commit credentials, certificates, provisioning profiles, notary profiles, tokens or personal data.
- Notes never leave the Mac. Network access is limited to the two documented rate requests (see [PRIVACY.md](PRIVACY.md)); any new request needs maintainer approval and PRIVACY.md + `PrivacyInfo.xcprivacy` updates.
- Diagnostics and logs must never contain note text.
- Do not copy code, names or assets from Numi or any other proprietary app.

## Definition of Done

- Acceptance criteria met; relevant unit tests pass; UI tests run when UI changed.
- No new compiler warnings; no regressions in existing behavior.
- Docs updated (Syntax, Architecture, Changelog `Unreleased` for user-facing changes).
- Independent review passed; task and log updated.
- Maintainer approved the merge.

## Requires human approval

Merging into `main`, pushing, tags and releases, publishing anything, new dependencies, new network requests, breaking changes to syntax or the notes file format, significant visual changes, and deleting branches.
