<h1 align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="Resources/Brand/B6-Champagne-Dark.svg">
    <img src="Resources/Brand/B6-Champagne-Light.svg" width="296" alt="WattMac">
  </picture>
</h1>

<p align="center">
  Mac이 지금 몇 와트를 쓰는지 메뉴 막대에서 확인하세요.
</p>

<p align="center">
  <a href="README.md" lang="en">English</a> · <strong>한국어</strong>
</p>

![WattMac 대시보드와 메뉴 막대에서 연 실시간 전력 흐름 팝오버](Docs/Overview.png)

<p align="center">
  <a href="Docs/Dashboard.png">대시보드</a> · <a href="Docs/Popover.png">팝오버</a>
</p>

[![CI](https://github.com/ddarkr/WattMac/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/ddarkr/WattMac/actions/workflows/ci.yml)
[![최신 릴리스](https://img.shields.io/github/v/release/ddarkr/WattMac)](https://github.com/ddarkr/WattMac/releases/latest)
[![MIT 라이선스](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

WattMac을 클릭하면 어댑터, 배터리, Mac 사이의 전력 흐름이 보입니다. 대시보드나 설정을 열려면 우클릭하세요.

WattMac은 Mac의 선호 언어에 따라 한국어, 영어, 일본어로 표시됩니다. WattMac에서만 다른 언어를 쓰려면 시스템 설정 → 일반 → 언어 및 지역 → 응용 프로그램에서 설정하세요.

## 설치

[최신 DMG](https://github.com/ddarkr/WattMac/releases/latest)를 열고 WattMac을 응용 프로그램 폴더로 드래그하세요. 현재 배포본은 임시 서명(ad-hoc)만 적용했고 Apple 공증을 받지 않아 macOS가 첫 실행을 차단할 수 있습니다.

| 기능 | 사용 조건 |
| --- | --- |
| 다운로드한 앱 | Apple Silicon MacBook, macOS 14 이상 |
| 충전 한도·일회성 완전 충전 | 해당 기능을 지원하는 Apple Silicon MacBook, macOS 26.4 이상 |
| 에너지 모드 변경 | 지원 기종, `/Applications`에 설치, 관리자 승인 |

## 업데이트

업데이트 항목이 없다면 먼저 업데이트 기능이 포함된 버전을 DMG로 직접 설치하세요. WattMac **설정 → 일반**에서 바로 업데이트를 확인하거나 기본으로 켜진 하루 한 번 자동 확인을 끌 수 있습니다. 자동 설치와 앱 재시작은 직접 켜야 합니다.

WattMac은 GitHub Releases에서 받은 업데이트 ZIP 파일의 서명을 확인합니다. 설치하려면 앱이 있는 폴더에 쓰기 권한이 필요합니다. Gatekeeper가 새 버전의 실행을 차단할 수 있고, 업데이트 후 에너지 모드 도우미를 다시 등록해야 할 수도 있습니다.

## 소스에서 빌드

macOS 14 이상과 Xcode 26 이상이 필요합니다. Command Line Tools만으로는 빌드할 수 없습니다.

```sh
make app
open dist/WattMac.app
```

업데이트 검증용 공개 키 없이 직접 빌드한 경우 새 버전은 수동으로 내려받아야 합니다.

<details>
<summary>배터리 설정과 권한</summary>

슬라이더로 충전 한도를 조절하세요. ‘지금 완전히 충전’을 누르면 이번에만 100%까지 충전합니다.

에너지 모드를 바꾸려면 `WattMac.app`을 `/Applications`로 옮겨 실행한 뒤 ‘모드 변경 허용…’을 누르세요. 도우미를 사용하려면 관리자 승인이 필요합니다. 시스템 설정 → 일반 → 로그인 항목 및 확장 프로그램에서 도우미를 승인하거나 권한을 해제할 수 있습니다.

전력 사용 기록은 이 Mac에만 저장됩니다. 보관 기간을 줄이면 기한이 지난 기록은 즉시 삭제됩니다.

</details>

## 기여하기

[버그 신고·기능 제안](https://github.com/ddarkr/WattMac/issues/new/choose) · [개발 가이드](CONTRIBUTING.md) · [행동 규범](CODE_OF_CONDUCT.md) · [취약점 비공개 신고](SECURITY.md) · [MIT 라이선스](LICENSE)
