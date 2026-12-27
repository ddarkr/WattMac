# Security policy

Security fixes target the [latest stable release](https://github.com/ddarkr/WattMac/releases/latest). Older releases do not receive separate patches.

[Report a vulnerability privately](https://github.com/ddarkr/WattMac/security/advisories/new) through GitHub. Please do not open a public issue or pull request for a suspected vulnerability, including problems with the privileged energy mode helper or access to local power history.

Include the affected version or commit, macOS version, installation method, steps to reproduce, and the impact. Remove usernames, serial numbers, credentials, and unrelated logs. Please keep the details private while we investigate and coordinate a fix.

For incorrect readings or unsupported features without a security impact, use the [issue forms](https://github.com/ddarkr/WattMac/issues/new/choose).

## Update integrity

Install the first updater-capable version manually from the [official releases](https://github.com/ddarkr/WattMac/releases). That installation supplies the trusted Ed25519 public key. WattMac checks the detached `.zip.sig` signature against the exact ZIP bytes before extraction. The signature covers the archive, not the release notes or the initial DMG. Builds without a trusted key cannot install updates in the app.

The updater runs with your account’s permissions, never through the privileged energy mode helper. The update signature does not replace Apple notarization. WattMac is ad-hoc signed and not notarized; Gatekeeper may block a new version.

If verification fails, WattMac leaves the installed app in place. If the new version fails to confirm startup, the updater attempts to restore the previous version. Keep using the last trusted copy. Do not run a rejected archive or bypass Gatekeeper. Report suspected tampering privately using the link above.
