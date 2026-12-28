# WattMac 작업 지침

WattMac은 Swift 6, SwiftUI, AppKit으로 만든 macOS 14 이상용 메뉴 막대 앱이다. 앱 번들 빌드에는 Xcode 26 이상이 필요하다.

## 변경 범위

- 조사·계획 요청은 읽기 전용이다. 기존 작업을 보존하고 요청과 무관한 파일은 수정하거나 포맷하지 않는다.
- 재설치, 실제 Mac의 전원 설정 변경, 커밋, 푸시, PR 생성·수정, 배포는 각각 명시적으로 요청받은 경우에만 한다.
- 새 의존성이나 추상화를 추가하기 전에 기존 코드와 macOS 기본 API로 해결할 수 있는지 확인한다.

## 코드 구조

[Sources/WattMac](Sources/WattMac) 안에서 변경할 위치를 고른다.

- `Controllers`는 창, 샘플링, 사용자 동작과 화면 상태를 관리한다. UI 상태는 `@MainActor`에서 갱신한다.
- `Views`는 화면을 구성하고 `Components`는 배터리, 차트 등 UI 요소를 그린다. 색상·간격·서체는 `DesignSystem`, 값 표기는 `Utilities`를 먼저 확인한다.
- `Models`에 전력 계산과 충전 정책을 둔다. 팝오버와 대시보드에서 같은 값을 따로 계산하지 않는다.
- `Services`에서 센서, 전원 제어, SQLite를 다룬다. 뷰에서 센서를 직접 읽거나 별도 타이머를 돌리지 않는다.

## 전력과 배터리

- 배터리 전력은 양수가 충전, 음수가 방전이다. 어댑터를 연결해도 방전될 수 있다. 상태 문구는 지연될 수 있는 `isCharging`보다 측정 전력을 우선한다.
- `0 W`, 측정 불가(`—`), 추정값(`≈`)을 구분한다. 공급과 소비가 달라도 실측값을 비율로 맞추지 않는다. 칩 전체와 하위 항목을 중복 합산하거나 ‘기타’를 임의로 세분하지 않는다.
- 샘플링 주기는 `SamplingState`에서 관리한다. 측정이 끊긴 구간은 그래프로 잇거나 누적 사용량(Wh)에 넣지 않는다.
- 충전 한도는 macOS 26.4 이상, Apple Silicon, PowerUI 메서드 서명과 기기 지원 여부를 확인한다. 미지원 시 조작을 막고, 지원 시 시스템이 제공하는 값만 적용한 뒤 다시 읽는다. 일회성 완전 충전을 영구 한도 100%로 구현하지 않는다.
- 관리자 도우미는 에너지 모드 변경에만 쓴다. `PowerModeDaemon`의 XPC 양방향 서명 검증과 현재 콘솔 사용자 확인을 유지한다.
- 앱 이름과 달리 `app.doda.PowerMonitor`, `app.doda.PowerMonitor.PowerMode`, `~/Library/Application Support/PowerMonitor/history.sqlite`는 기존 설정·도우미 등록·기록에 쓰인다. 이름 정리 대상으로 바꾸지 않는다.

## 화면과 문서

- 메뉴 막대 배터리 아이콘은 값이 바뀌어도 너비를 유지한다. 내부 잔량은 `%` 없이 가운데 맞추고 충전 전력이 양수일 때만 번개를 표시한다. 접근성 레이블에는 단위를 남긴다.
- 어댑터가 분리되면 흐름도에서 해당 가지와 여백을 없앤다. 팝오버는 바깥 클릭으로 닫혀야 한다. 전환 효과는 동작 줄이기와 투명도 줄이기 설정을 따른다.
- [영문 README](README.md)와 [한국어 README](README.ko.md)는 같은 내용을 짧게 쓴다. 로고와 실제 화면을 앞에 두고, 예시 그래프 안내나 언어 로드맵은 넣지 않는다.
- 이미지는 PNG를 직접 편집하지 않는다. [화면 배치](Docs/Overview.svg)나 [공유 썸네일](Resources/Brand/SocialPreview.svg) 원본을 수정하고 `librsvg`가 설치된 환경에서 `make previews`로 다시 만든다.

## 릴리스

- 릴리스 노트는 [v1.2](https://github.com/ddarkr/WattMac/releases/tag/v1.2)처럼 영어로 짧게 쓴다. 별도 서문 없이 `## Changes`로 시작한다.
- 직전 공개 버전과 비교해 사용자가 체감할 주요 변경점을 항목당 한 문장으로 쓴다. 홍보 문구, 구현 과정, 자동 생성된 PR 목록은 넣지 않는다.
- 변경점 바로 아래에 설치 방법을 짧게 안내한다. 호환성이 달라지거나 수동 설치 등 별도 조치가 필요하면 대상 버전과 해야 할 일을 명시한다.
- `## Signing and notarization`에서는 업데이트 파일의 서명 검증과 앱 자체의 Apple 공증을 구분한다. 미공증 빌드라면 macOS가 첫 실행을 차단할 수 있다고 안내한다.
- 공개 전에 변경점과 설치 안내, 서명·공증 상태가 실제 배포본과 일치하는지 확인한다.

## 검증

- Swift 스타일은 [.swiftformat](.swiftformat)과 [.swiftlint.yml](.swiftlint.yml)을 따른다. `make lint`는 검사만 하고 `make format`은 패키지와 소스, 테스트 전체를 수정한다.
- 동작을 바꾸면 [관련 XCTest](Tests/WattMacTests)와 호출부 테스트를 실행한다. 예: `swift test --filter 'FlowTests|MonitorTests'`. 설정과 기록 테스트에는 별도 UserDefaults 도메인과 임시 DB를 쓴다.
- UI 변경은 `make app`으로 만든 `dist/WattMac.app`의 실제 화면에서 확인한다. 사용자 포커스를 옮기거나 기존 설치본을 종료하지 않는다. 시안이나 빌드 성공을 화면 검증으로 대신하지 않는다.
- 전체 [CI](.github/workflows/ci.yml) 절차는 `make tools` → `make check` → `make analyze` → `make dmg`다. `make tools`는 누락된 도구를 Homebrew로 설치한다. 명령 정의는 [Makefile](Makefile)을 따른다.
- 결과는 한국어 존댓말로 짧게 보고한다. 실행한 검사와 결과, 확인하지 못한 범위를 구분한다. UI 변경 PR에는 개인정보를 가린 실제 화면을 첨부한다.
