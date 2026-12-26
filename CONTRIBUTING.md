# Contributing to WattMac

English, Korean, and Japanese are welcome. Please follow the [code of conduct](CODE_OF_CONDUCT.md). Report [security issues privately](SECURITY.md).

## Report a problem or suggest a change

[Search existing issues](https://github.com/ddarkr/WattMac/issues?q=is%3Aissue) first. Use the [power and battery form](https://github.com/ddarkr/WattMac/issues/new?template=02-power-report.yml) for readings, charging, or hardware support. Use the [other forms](https://github.com/ddarkr/WattMac/issues/new/choose) for app bugs and feature requests. Remove personal information from screenshots and logs.

## Build and test

Use macOS 14 or later and full Xcode 26 or later. Fork the repository, clone your fork, and create a branch from `main`.

~~~sh
make setup
make app
open dist/WattMac.app
~~~

`make setup` installs missing SwiftLint and SwiftFormat tools via Homebrew and enables the pre-commit hook if no hooks are configured. Use `make tools` for the tools alone.

- Run the relevant XCTest cases as you work, for example `swift test --filter 'FlowTests|MonitorTests'`. Use temporary databases and isolated preferences in tests.
- Run `make check` for formatting, lint, localization and tests. CI also runs `make analyze` and `make dmg`. Unlike the checks, `make format` rewrites files across the project.
- Keep user-facing strings in `Resources/Localizable.xcstrings` in English, Korean, and Japanese. Use `make check-localizations` to check the catalog.

## Open a pull request

Explain the problem and what changes for users. Link related issues and list the checks you ran, including anything you couldn't verify. For power or charging changes, report the Mac model, macOS version, and actual power conditions tested. Distinguish an unavailable reading from zero and an estimate from a measurement.

For UI changes, include screenshots of the running app, before and after where possible. Crop or redact private information. For documentation images, keep the original proportions and regenerate the [layouts](Docs/Overview.svg) with `make previews` and librsvg.

Contributions are licensed under the [MIT License](LICENSE).
