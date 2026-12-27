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

## Sign updates (maintainers)

`make app` and `make dmg` work without credentials. Those builds cannot install updates in-app unless you supply `WATTMAC_UPDATE_PUBLIC_KEY` (base64 of the 32 raw Ed25519 public key bytes) when building. The Makefile inserts it into the bundled `Info.plist` before code signing. Never give `make` the private key.

Restrict `v*` tag creation to trusted maintainers and review the tagged code, including workflows and signing scripts. Only the tag release workflow passes the Actions secret to the key derivation and signing steps. Pull request builds need no key.

For the **first release only**, create a key on a trusted Mac with shell tracing disabled. `generate` writes only the base64 private key to stdout. Pipe it directly to an encrypted vault, never to the terminal, a file, or a log. For example, with the 1Password CLI and GitHub CLI authenticated:

~~~sh
set +x
set -o pipefail
swift Scripts/SignUpdate.swift generate | op document create - --title 'WattMac update signing key'
op document get 'WattMac update signing key' | gh secret set WATTMAC_UPDATE_PRIVATE_KEY --repo ddarkr/WattMac
~~~

Keep the vault document as a recoverable backup with restricted access. GitHub won't return the secret. To restore it, repeat only the `op document get` pipeline. The secret is base64 of exactly 32 raw bytes, not PEM. With `WATTMAC_UPDATE_PRIVATE_KEY` injected into the script environment by your vault, `swift Scripts/SignUpdate.swift public-key` prints only the public key; `swift Scripts/SignUpdate.swift sign <path.zip>` prints the detached base64 signature of the exact ZIP bytes.

Missing or malformed keys stop the release. A different valid key can sign a build, but existing installations will reject it. Compare the embedded public key with the one you provisioned before publishing. Losing the key without a backup requires a manual reinstall to establish new trust. If it leaks, stop publishing and report it privately: anyone holding it can sign updates.

## Publish a release

1. Increase both `CFBundleShortVersionString` and the integer `CFBundleVersion` in `Info.plist`. After review, push a tag matching `v` plus the short version exactly. A mismatched tag fails CI.
2. Wait for **Draft release** to finish. Check that the draft contains `WattMac-<version>-arm64.dmg`, its `.dmg.sha256`, `WattMac-<version>-arm64.zip`, and its `.zip.sig`. Verify the DMG checksum with `shasum -a 256 -c WattMac-<version>-arm64.dmg.sha256` using the actual version. Never repack the ZIP after signing.
3. Test the app on a Mac. Confirm the ZIP contains `WattMac.app` at the root and that both copies use the expected `WattMacUpdatePublicKey`. The update signature does not replace Apple notarization or bypass Gatekeeper.
4. Start the draft notes with a short user-facing summary of what changed and any required action. The app displays release notes. Keep the installation and notarization notice, review the generated notes, then manually publish the draft as the latest stable release.
