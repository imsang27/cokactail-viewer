# CokacRemote Viewer (macOS 클라이언트)

CokacRemote 호스트에 접속하는 개인용 macOS 뷰어입니다. 호스트가 제공하는 웹 뷰어를 크롬
대신 이 앱의 WebKit 창에 띄우고, 원격 화면이 앞에 있는 동안 **모든 키를 호스트로**
보냅니다. 이 Mac(로컬 macOS)은 어떤 키에도 반응하지 않습니다.

## 규칙

원격 화면이 보이고 이 앱이 맨 앞에 있으면 **캡처 상태(armed)**가 됩니다. 이때:

- 일반 키, `⌘`·`⌃`·`⌥`·`⇧` 조합, modifier 단독 입력, Caps Lock, Fn(🌐), 기능 키,
  볼륨·재생 키를 **전부** HID 단계에서(WindowServer가 처리하기 전에) 가로챕니다.
  `⌘Tab`, `⌘Space`, `⌘Q`, `⌘W`, `⌘H`, `⌃←/→`, `⌘⇧3/4/5`, `⌘⌥⎋`, `⌃Space`도 모두
  호스트로 갑니다.
- 호스트가 받을 수 없는 키(밝기, 키보드 조명, 꺼내기, Mission Control·Launchpad·받아쓰기
  전용 키)도 로컬 macOS에는 전달하지 않고 버립니다.
- **유일한 예외 `⌃⌥⇧⌘⎋`:** 호스트에서 눌린 키를 모두 떼고, 캡처를 풀고, 앱을 숨겨서
  macOS에 포커스를 돌려줍니다. 앱을 다시 클릭하거나 앞으로 가져오면 캡처가 다시 켜집니다.

캡처가 풀리는 경우는 아래뿐입니다. 창 제목 아래에 현재 상태가 표시됩니다.

| 상황 | 이유 |
|---|---|
| 다른 앱이 앞에 있을 때 | 이때는 이벤트 탭 자체를 끕니다. 다른 앱의 키 입력은 이 앱을 거치지 않습니다. |
| 호스트의 비밀번호 입력 폼이 떠 있을 때 | 페이지에 있는 유일한 텍스트 입력란이라 로컬 타이핑이 필요합니다. |
| 이 앱의 대화상자가 열려 있을 때 | 호스트 연결 창, 오류 창, 파일 선택 창 |

## 클립보드

- **이 Mac → 호스트:** `⌘V`도 호스트로 가로챈 뒤, 앱이 페이지에서 직접 붙여넣기를 실행합니다.
  그래서 뷰어의 클립보드 동기화가 크롬에서와 똑같이 동작합니다.
- **호스트 → 이 Mac:** 페이지의 `navigator.clipboard.writeText`를 앱이 받아 시스템
  클립보드에 씁니다. 연결된 호스트 페이지에서 온 요청만 처리합니다.

## 영상이 멎을 때

호스트의 웹 뷰어는 연결 상황에 따라 영상 수신기의 `jitterBufferTarget`을 바꿉니다.
WebKit에서는 이 값이 양수에서 자동으로 바뀔 때 RTP `playout-delay` 확장과 결합해
디코딩은 진행되지만 새 프레임이 표시되지 않는 현상이 재현됐습니다.
[WebKit의 재생 시간 계산](https://github.com/WebKit/WebKit/blob/main/Source/ThirdParty/libwebrtc/Source/webrtc/modules/video_coding/timing/timing.cc)과
[렌더링 대기열](https://github.com/WebKit/WebKit/blob/main/Source/ThirdParty/libwebrtc/Source/webrtc/video/render/video_render_frames.cc)에서
즉시 표시용 시각 0이 직전 시각보다 이른 프레임으로 처리될 수 있습니다.

앱은 최초 연결과 오디오 추가 협상에서 호스트로 보내는 SDP의 영상 부분에서 이 확장만 제외합니다.
코덱 선택, 대역폭 제어, 오디오, 입력 채널과 브라우저의 로컬 SDP는 유지합니다.
재생 지연은 수신기가 결정하므로 환경에 따라 지연 시간이 달라질 수 있습니다.

연결된 원격 화면이 보이는 동안 1초마다 영상 수신, 디코딩과 표시 상태를 비교합니다.
두 번의 연속 측정에서 이상이 이어지면 다음과 같이 처리합니다.

- 영상 패킷이나 프레임이 계속 오는데 디코딩이 멎으면 호스트에 키프레임을 요청합니다.
  화면이 정지해 전송이 없는 경우에는 최근 입력이 있을 때만 요청합니다. 요청 간격은 최소 5초입니다.
- 디코딩 중 표시만 멎으면 로그에 기록합니다. 영상 소스를 비우거나 재연결하지 않습니다.
- 영상이 일시 정지된 경우에는 재생을 재개합니다. 영상 소스, 오디오와 입력 채널을 그대로 유지합니다.

카운터가 정상이어도 화면이 멎어 보이면 마우스로 **보기 → 영상 다시 표시**를 선택하세요.
로그에 `manual refresh` 표시를 남기고 키프레임을 요청합니다. 요청 간격은 최소 5초입니다.
표시 콜백은 화면 합성 단계로 넘어간 프레임을 세므로 실제 모니터에 표시된 결과까지 확인할 수는 없습니다.

### 진단 로그

`~/.cokacremoteclient/log.txt`에 UTC 시각으로 기록합니다. 다시 실행해도 이어 쓰며,
5 MiB를 넘기면 기존 내용을 같은 폴더의 `log.previous.txt`에 보관합니다.
문제 직전부터 복구 직후까지 다음 기록을 함께 확인하세요.

| 기록 | 의미 |
|---|---|
| `offer kind=initial playoutDelay=removed` | 호스트로 보낸 영상 제안에서 해당 확장을 제외함. 원래 없으면 `absent` |
| `timing playoutDelay=off` / `jitterTargetMs` | 호스트의 응답에서 확장이 빠진 것을 확인함. 수신기 설정값은 밀리초 또는 `auto` |
| `emitted` / `rendered` / `playerFrames` | 영상 지터 버퍼에서 나온 프레임 수, WebRTC 렌더링 수, 영상 요소의 프레임 수 |
| `frameTime` / `frameRtp` | 마지막 표시 콜백에서 받은 미디어 시각과 RTP 타임스탬프 |
| `stream pc…` | 연결 번호, 코덱, 수신량, 디코딩 FPS(`fps`), 표시 FPS(`shown`), 재생 시계, 손실과 지연. 측정 불가는 `-`로 표기 |
| `GAP NO-MEDIA` / `FRAME-GAP` / `DECODE-GAP` | 입력 후 수신 없음 / 수신 바이트 증가 중 디코딩 정지 / 완성 프레임 수 증가 중 디코딩 정지 |
| `GAP PRESENT-GAP` / `CLOCK-GAP` / `PAUSED` | 표시 콜백 정지 / 표시 통계가 없고 재생 시계 정지 / 재생 일시 정지 |
| `ACTION` / `RESUMED` | 수행한 조치 / 진행이 다시 관측된 단계와 경과 시간 |
| `timer gapMs` / `main timer gapMs` | 웹 페이지 또는 앱의 타이머 지연. 절전이나 창 상태와 함께 확인 |

영상 진단은 최근 입력 유무만 기록합니다. 기존 앱 로그에는 호스트 이름, 단축키와 보조 키 정보가 포함될 수 있습니다.
진단 내용을 공유할 때는 필요한 구간의 `stream` 줄을 추려 주세요.

## 설치

서명과 Apple 공증을 마친 빌드가 [Releases](https://github.com/kstost/cokactail-viewer/releases)에 있습니다.
DMG를 열어 CokacRemote Viewer를 Applications로 옮기세요. macOS 13 이상이 필요합니다.

직접 빌드하려면 Swift 5.10 이상과 `Developer ID Application` 인증서가 필요합니다.

```sh
SIGN_IDENTITY="Developer ID Application: 이름 (TEAMID)" ./build.sh
open "/Applications/CokacRemote Viewer.app"
```

## 사용

1. 처음 실행하면 **손쉬운 사용** 권한을 요청합니다. 시스템 설정 → 개인정보 보호 및 보안 →
   손쉬운 사용에서 "CokacRemote Viewer"를 켜세요. 권한이 없는 동안에는 창 제목에 경고가
   표시되고, 키는 로컬에서 처리됩니다.
2. 호스트 주소를 입력합니다. 예: `my-mac.your-tailnet.ts.net` (`https://`와 `:7443`은
   생략 가능). 마지막에 접속한 호스트는 다음 실행 때 자동으로 연결됩니다.
3. 호스트의 원격 접속 비밀번호를 입력합니다. 앱을 다시 실행하거나 페이지를 새로 고치면
   다시 묻습니다.

앱 종료, 다른 호스트 연결, 로컬 전체화면 같은 앱 자체 조작은 `⌃⌥⇧⌘⎋`로 포커스를 돌려받은
뒤 메뉴나 마우스로 하세요. 창의 초록 버튼과 메뉴는 마우스로 언제든 쓸 수 있습니다.

## 안전장치

- **시스템 단축키:** HID 탭을 보조하려고, 캡처 중에만 macOS 시스템 단축키(앱 전환,
  Spotlight, Mission Control, Spaces, 스크린샷, 입력 소스 전환 등)를 잠시 끕니다. AltTab도
  쓰는 비공개 API(`CGSSetSymbolicHotKeyEnabled`)를 씁니다. 캡처가 풀리는 즉시 원래대로
  돌리고, 원래 꺼져 있던 단축키는 건드리지 않습니다.
- **비정상 종료:** 크래시가 나면 시그널 핸들러가 바로 단축키를 되돌립니다. 강제 종료로
  되돌리지 못했다면, 다음 실행 때 되돌립니다. `⌘Tab`이 안 되면 이 앱을 한 번 실행했다가
  종료하세요.
- **앱이 멈췄을 때:** macOS가 응답 없는 이벤트 탭을 자동으로 끄므로 키보드가 로컬로
  돌아옵니다. 그다음 `⌘⌥⎋`로 강제 종료할 수 있습니다.
- **보안 키보드 입력:** 다른 앱이 보안 키보드 입력(Secure Event Input)을 켜면 macOS가 모든
  이벤트 탭에 키를 주지 않습니다. 이때는 창 제목에 경고가 뜹니다.

## 알려진 한계

- **하드웨어 단계에서 처리되는 키:** 전원 버튼, Touch ID, Caps Lock 표시등은 가로챌 수
  없습니다. 🌐 키의 일부 동작도 하드웨어 단계에서 처리되면 가로채지지 않을 수 있습니다.
- **영상 코덱:** WebKit(Safari 엔진)을 쓰므로 크롬과 달리 HEVC 대신 H.264로 연결될 수
  있습니다.
- **WebKit 요소 전체화면:** 뷰어의 전체화면 버튼으로 켠 전체화면에서는 `Esc`도 호스트로
  갑니다. 툴바나 `⌃⌥⇧⌘⎋`로 나오세요.

## 구조

| 파일 | 역할 |
|---|---|
| `KeyRouter.swift` | 키를 넘길지, 호스트로 보낼지, 버릴지 정하는 규칙 (AppKit 의존 없음) |
| `KeyMap.swift` | macOS 키 코드 → 호스트가 쓰는 W3C `KeyboardEvent.code` 변환표 |
| `KeyCapture.swift` | HID 이벤트 탭, 시스템 단축키, 크래시 가드, 보안 입력 감지 |
| `StreamMonitor.swift` | 영상 진행 상태 확인, 복구와 진단 로그 |
| `ViewerController.swift` | WebKit 창, 페이지 상태·클립보드 연결, 다운로드, 파일 선택 |
| `AppDelegate.swift` | 메뉴, 권한, 앱 활성화 상태 처리 |


영상 상태 판정과 복구 동작을 테스트하려면 프로젝트 루트에서 `node --test Tests/StreamMonitor.test.mjs`를 실행하세요.


### WebKit 재생 지연 회귀 테스트

Linux에서 실제 TailRTC 송신기와 Playwright WebKit을 연결하는 선택 테스트입니다.
Swift, CMake, OpenSSL 3 개발 파일, libx264가 포함된 FFmpeg, Python Playwright와 WebKit이 필요합니다.
호스트 저장소(`cokactail`)의 `tailrtc` 폴더가 필요합니다. `--rtc`로 그 경로를 지정하세요.

```sh
python3 Tests/playout/replay.py --ip <이 컴퓨터의 IPv4 주소>
```

단색 H.264 영상으로 수신기 설정을 자동 → 30ms → 자동 → 50ms → 자동 순으로 바꿉니다.
수정 전과 후의 각 구간에서 `decoded`와 `shown`이 함께 증가하는지 확인합니다.

## 릴리스 만들기

`Packaging/Info.plist`의 버전을 올려 커밋한 뒤 Mac에서 `scripts/make-dmg.sh`를 실행합니다.
인증서와 공증 프로필을 찾고, 빌드·서명·공증을 거쳐 `dist/`에 DMG, `SHA256SUMS.txt`, 릴리스 노트를
만들고 커밋에 `v<버전>` 태그를 답니다. 푸시와 게시는 하지 않고 마지막에 그 명령을 알려 줍니다.
옵션은 `scripts/make-dmg.sh --help`로 볼 수 있습니다.

## 라이선스와 출처

CokacRemote Viewer는 [GNU Affero General Public License v3.0](LICENSE)으로 배포합니다.
소스 코드는 <https://github.com/kstost/cokactail-viewer>에 있습니다.

    Copyright (C) 2026 CokacRemote Viewer Contributors

    This program is free software: you can redistribute it and/or modify it under the
    terms of the GNU Affero General Public License as published by the Free Software
    Foundation, version 3 of the License.

    This program is distributed in the hope that it will be useful, but WITHOUT ANY
    WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A
    PARTICULAR PURPOSE. See the GNU Affero General Public License for more details.

이 앱은 [CokacRemote](https://github.com/kstost/cokactail) 호스트의 웹 뷰어를 띄우는 별도 프로그램입니다.
CokacRemote는 Lewis Orton의 [TailRemote](https://github.com/LewisOrton/tailremote)(AGPL-3.0)를 수정한 것이고,
이 뷰어도 다음 부분에서 그 코드에 기대고 있어 같은 라이선스를 따릅니다.

- `Sources/CokacRemoteViewer/KeyMap.swift`의 키 코드 표는 호스트의 입력 표에 맞춰 작성했습니다.
- `Tests/playout/`의 재생 테스트는 호스트 저장소의 TailRTC를 함께 빌드해 사용합니다.
- 실행 중에는 호스트가 내려주는 웹 뷰어 페이지에 스크립트를 주입해 동작합니다.

TailRemote의 공식 제품이 아니며 원작자와 관련이 없습니다.
