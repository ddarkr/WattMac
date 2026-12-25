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

Click WattMac to see how power flows between your adapter, battery and Mac. Right-click to open the dashboard or settings.

WattMac follows your Mac’s preferred languages and supports English, Korean, and Japanese. To change just WattMac’s language, go to System Settings → General → Language & Region → Applications.

## Build and run

Requires macOS 14+ and the full Xcode 26+ installation.

```sh
make app
open dist/WattMac.app
```

<details>
<summary>Battery settings and permissions</summary>

On supported Apple silicon Macs running macOS 26.4 or later, use the slider to set a charge limit. Choose **Charge to Full Now** to charge to 100% once without changing the limit.

Only energy mode changes require administrator approval. Move `WattMac.app` to `/Applications`, open it there and choose **Allow Mode Changes…**. Approve or disable the helper in System Settings → General → Login Items & Extensions.

Power history stays on your Mac. Shortening the retention period immediately deletes older readings outside the new range.

</details>

<details>
<summary>Development and images</summary>

Install the development tools with `make setup`. Run `make check` for formatting, lint, translation checks and tests, or `make dmg` to build a disk image.

Keep the same aspect ratios when replacing screenshots. Both languages share one [layout](Docs/Overview.svg). With `librsvg` installed, run `make previews` to rebuild both overviews and the [social preview](Resources/Brand/SocialPreview.svg).

</details>
