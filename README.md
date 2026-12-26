<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Resources/Brand/B6-Champagne-Dark.svg">
    <img src="Resources/Brand/B6-Champagne-Light.svg" width="296" alt="WattMac">
  </picture>
</h1>

<p align="center">
  See how many watts your Mac is using, right in the menu bar.
</p>

<p align="center">
  <strong>English</strong> · <a href="README.ko.md" lang="ko">한국어</a>
</p>

![WattMac dashboard and live power flow popover opened from the menu bar](Docs/Overview.en.png)

<p align="center">
  <a href="Docs/Dashboard.en.png">Dashboard</a> · <a href="Docs/Popover.en.png">Popover</a>
</p>

[![CI](https://github.com/ddarkr/WattMac/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/ddarkr/WattMac/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/ddarkr/WattMac)](https://github.com/ddarkr/WattMac/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

Click WattMac to see how power flows between your adapter, battery and Mac. Right-click to open the dashboard or settings.

WattMac follows your Mac’s preferred languages and supports English, Korean, and Japanese. To change just WattMac’s language, go to System Settings → General → Language & Region → Applications.

## Install

[Download the latest DMG](https://github.com/ddarkr/WattMac/releases/latest), open it and drag WattMac to Applications. The current build is ad-hoc signed and not notarized by Apple. macOS may block it on first launch.

| Feature | Requirements |
| --- | --- |
| Downloadable app | Apple silicon MacBook, macOS 14+ |
| Charge limit and one-time full charge | Supported Apple silicon MacBook, macOS 26.4+ |
| Energy mode changes | Supported Mac, app in `/Applications`, administrator approval |

## Build from source

Requires macOS 14+ and the full Xcode 26+ installation.

```sh
make app
open dist/WattMac.app
```

<details>
<summary>Battery settings and permissions</summary>

Use the slider to set a charge limit. Choose **Charge to Full Now** to charge to 100% once without changing the limit.

Only energy mode changes require administrator approval. Move `WattMac.app` to `/Applications`, open it there and choose **Allow Mode Changes…**. Approve or disable the helper in System Settings → General → Login Items & Extensions.

Power history stays on your Mac. Shortening the retention period immediately deletes older readings outside the new range.

</details>

## Contribute

[Report a bug or request a feature](https://github.com/ddarkr/WattMac/issues/new/choose) · [Development guide](CONTRIBUTING.md) · [Code of conduct](CODE_OF_CONDUCT.md) · [Report a vulnerability privately](SECURITY.md) · [MIT License](LICENSE)
