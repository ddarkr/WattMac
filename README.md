# WattMac

macOS 14 이상에서 어댑터, 배터리, Mac 사이의 전력 흐름과 사용 기록을 보여 주는 메뉴 막대 앱입니다.

메뉴 막대의 WattMac을 클릭하면 현재 소비 전력과 충전 상태가 보입니다. 우클릭하거나 Control을 누른 채 클릭하면 대시보드와 설정을 열 수 있습니다.

아래 화면은 실제 센서 값과 예시 전력 기록으로 렌더링했습니다. 팝오버의 고사용 앱 목록은 끈 상태입니다.

![팝오버의 실시간 전력 흐름](Docs/Popover.png)

대시보드에서 시간대별 전력 사용량을 살펴보고, 설정에서 메뉴 막대에 표시할 항목과 기록 보관 기간을 바꿀 수 있습니다.

![대시보드의 전력 사용 기록](Docs/Dashboard.png)

## 권한과 지원 범위

- **에너지 모드 변경**에만 관리자 승인이 필요한 도우미를 사용합니다. 앱을 응용 프로그램 폴더에 넣고 ‘모드 변경 허용…’을 선택한 뒤 시스템 설정의 로그인 항목에서 승인하세요. WattMac의 백그라운드 실행을 끄면 변경 권한이 해제됩니다.
- **충전 한도**는 macOS 26.4 이상에서 시스템이 지원하는 Apple Silicon Mac에서만 설정할 수 있습니다. 선택 가능한 한도와 일시적으로 100%까지 충전할 수 있는지는 기기와 충전 상태에 따라 다릅니다.
- 전력 측정과 충전 제어에 비공개 인터페이스인 SMC, IOReport, PowerUI를 사용합니다. Mac 모델이나 macOS 업데이트에 따라 일부 측정값이나 제어 기능을 사용할 수 없습니다.

측정 기록은 `~/Library/Application Support/PowerMonitor/history.sqlite`에 저장합니다. 기존 설정과 도우미 등록을 유지하기 위해 앱과 도우미의 식별자는 각각 `app.doda.PowerMonitor`, `app.doda.PowerMonitor.PowerMode`를 사용합니다.

## 로컬 빌드

Swift 6와 `Resources/WattMac.icon`을 컴파일할 수 있는 Xcode 26 이상이 필요합니다. Command Line Tools만 설치한 경우 전체 Xcode를 설치하고 Xcode 설정의 Locations에서 해당 버전을 선택하세요.

```sh
make app
open dist/WattMac.app
```

`make dmg`는 앱을 빌드해 `dist/WattMac.dmg`로 묶습니다. 기본 서명은 ad hoc이며 `SIGN_IDENTITY`로 서명 인증서를 지정할 수 있습니다.

## 개발

Git 저장소 루트에서 `make setup`을 실행하세요. Homebrew로 누락된 SwiftFormat과 SwiftLint를 설치하고 이 저장소에만 `.githooks`를 연결합니다. 커밋 전 훅은 스테이징한 Swift 파일의 내용만 검사하며 파일이나 스테이징 상태를 바꾸지 않습니다.

기존 Git 훅이나 `core.hooksPath`가 있으면 그대로 둡니다. VS Code에서는 작업 공간에서 권장하는 SwiftFormat과 SwiftLint 확장을 설치하면 Swift 파일을 저장할 때 자동으로 포맷하고 검사합니다.

| 명령 | 동작 |
| --- | --- |
| `make format` | SwiftFormat으로 `Package.swift`, `Sources`, `Tests` 정리 |
| `make lint` | 포맷 검사와 SwiftLint 엄격 모드 검사 |
| `make analyze` | 별도 빌드의 컴파일 기록으로 미사용 import 검사 |
| `make check` | 포맷 검사, 린트, `swift test` 실행 |
| `make clean` | `.build`, `dist`, 로컬 포맷·린트 캐시 삭제 |

GitHub Actions는 푸시와 풀 리퀘스트마다 macOS에서 `make check`, `make analyze`, `make dmg`를 실행합니다.

## 구조

`Sources/WattMac`은 하나의 Swift 실행 타깃입니다. `App`에서 앱과 도우미의 실행 경로를 나누고, `Controllers`에서 창과 측정 상태를 관리합니다. `Services`는 센서 읽기, 전원 제어, SQLite 저장을 담당합니다. `Models`에 측정값과 통계 타입을, `Views`와 `Components`에 화면과 공용 UI를 둡니다. 테스트는 `Tests/WattMacTests`에 있습니다.
