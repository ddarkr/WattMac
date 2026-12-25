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

WattMac을 클릭하면 어댑터, 배터리, Mac 사이의 전력 흐름이 보입니다. 대시보드나 설정을 열려면 우클릭하세요.

WattMac은 Mac의 선호 언어에 따라 한국어, 영어, 일본어로 표시됩니다. WattMac에서만 다른 언어를 쓰려면 시스템 설정 → 일반 → 언어 및 지역 → 응용 프로그램에서 설정하세요.

## 빌드와 실행

macOS 14 이상과 Xcode 26 이상이 필요합니다. Command Line Tools만으로는 빌드할 수 없습니다.

```sh
make app
open dist/WattMac.app
```

<details>
<summary>배터리 설정과 권한</summary>

충전 한도를 지원하는 Apple Silicon Mac(macOS 26.4 이상)에서는 슬라이더로 한도를 조절할 수 있습니다. ‘지금 완전히 충전’을 누르면 이번에만 100%까지 충전합니다.

관리자 승인은 에너지 모드를 바꿀 때만 필요합니다. `WattMac.app`을 `/Applications`로 옮겨 실행한 뒤 ‘모드 변경 허용…’을 누르세요. 시스템 설정 → 일반 → 로그인 항목 및 확장 프로그램에서 도우미를 승인하거나 권한을 해제할 수 있습니다.

전력 사용 기록은 이 Mac에만 저장됩니다. 보관 기간을 줄이면 기한이 지난 기록은 즉시 삭제됩니다.

</details>

<details>
<summary>개발과 이미지 갱신</summary>

`make setup`으로 개발 도구를 설치하세요. `make check`는 포맷 검사와 린트, 번역 검사, 테스트를 실행하고 `make dmg`는 디스크 이미지를 만듭니다.

스크린샷은 같은 비율로 교체하세요. 한국어판과 영문판은 [화면 배치](Docs/Overview.svg)를 공유합니다. `librsvg`를 설치하고 `make previews`를 실행하면 두 언어의 대표 이미지와 [공유용 썸네일](Resources/Brand/SocialPreview.svg)이 갱신됩니다.

</details>
