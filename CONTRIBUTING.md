# Contributing to Sumline

Thanks for helping. Sumline is small and maintained by one person with AI coding agents, so focused changes are the easiest to accept.

## Before you start

- For bugs, open an issue with the [bug report template](.github/ISSUE_TEMPLATE/bug_report.md): the minimal lines that reproduce it (nothing private), what you expected and your macOS version.
- For features or visual changes, open an issue with the [feature request template](.github/ISSUE_TEMPLATE/feature_request.md) first so we can agree on the approach.

## Setup

- macOS 27 or later on Apple silicon, Xcode 27 or later.
- `git clone https://github.com/Aridisco/Sumline.git`, then open `Sumline.xcodeproj` and run the **Sumline** scheme.
- No third-party dependencies to install. If Xcode asks about signing, choose your own team or build ad-hoc as below.

## Tests

Unit tests (what CI runs):

```bash
xcodebuild -project Sumline.xcodeproj -scheme Sumline -destination 'platform=macOS' \
  -only-testing:SumlineTests test \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=
```

Drop `-only-testing:SumlineTests` to also run the UI tests, which take control of the app on screen. Tests never touch your real notes and never call the rate services.

## Conventions

- Swift and SwiftUI, AppKit only where SwiftUI is not enough (the editor).
- The calculation engine (`Sumline/Core`) stays free of UI code. Numbers come only from the engine; AI suggestions are validated by it.
- Colors and fonts come from `SumlineAppearance`; user-facing strings go through `Localizable.xcstrings` (English).
- Keep changes small and avoid new dependencies.
- Add a test for new logic or for the bug you fix. Update `docs/Syntax.md` when syntax changes.
- Keep VoiceOver, keyboard access, Increase Contrast and Reduce Motion working.

## Pull requests

1. Branch from `main`.
2. Keep one topic per pull request, with a clear description and screenshots for UI changes. The [pull request template](.github/pull_request_template.md) has the checklist.
3. Make sure unit tests pass and no new compiler warnings appear.
4. Add a line under `Unreleased` in `CHANGELOG.md` for user-facing changes.
5. A maintainer reviews and merges.

By contributing you agree that your contribution is licensed under the [MIT License](LICENSE).

## Security

Please do not report vulnerabilities in public issues; see [SECURITY.md](SECURITY.md).
