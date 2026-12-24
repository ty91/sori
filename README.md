# Sori

Soniox 실시간 음성 인식으로 어느 앱에서나 받아쓰는 도구입니다.

## 구조

- `packages/SoriCore`: Soniox 연결, 재연결, 글자 조립, 설정, API 키 저장. macOS와 iOS가 함께 씁니다.
- `packages/SoriUI`: 목소리에 반응하는 고리 파형, 글자 등장 효과, 유리 배경. macOS와 iOS가 함께 씁니다.
- `apps/macos`: 메뉴 막대 앱. 단축키, 마이크 녹음, 실시간 창, 붙여넣기를 맡습니다.

마이크 녹음과 글자 입력은 플랫폼마다 다르므로 각 앱에 둡니다. 앱은 `DictationSession`에 16kHz 모노 16비트 PCM을 넘기고 이벤트를 받습니다.

연결이 끊기면 `DictationSession`은 Soniox가 확정하지 않은 음성부터 다시 보냅니다. 재시도에 모두 실패해도 음성을 메모리에 보관하므로 다시 시도할 수 있습니다.

## 설치

Xcode에 Apple 개발자 계정으로 로그인한 상태에서 실행합니다.

```sh
./scripts/install-macos.sh
```

Sori를 실행한 상태에서 다시 열면 설정 창이 뜹니다. API 키는 설정 창에서 입력합니다. `SORI_API_KEY` 환경 변수를 주고 앱을 실행해도 키체인에 저장됩니다.

## 사용

- `⌃⌥D`: 한 번 누르면 시작하고 다시 누르면 끝납니다. 누르고 있으면 떼는 순간 끝납니다.
- 설정 창 가운데의 키캡을 누르고 새 단축키를 누르면 바뀝니다. 조합키 외에 `⌘ ⌘`처럼 한 키를 두 번 누르는 방식과 `fn` 한 번도 됩니다. 이 방식은 손쉬운 사용 권한이 필요합니다.
- `Esc`: 취소합니다. 그때까지 받아쓴 글은 메뉴의 "마지막 받아쓰기 복사"에 남습니다.

글자를 커서 위치에 넣으려면 손쉬운 사용 권한이 필요합니다. 권한이 없으면 클립보드에 복사합니다.

## 테스트

```sh
swift test --package-path packages/SoriCore
swift test --package-path packages/SoriUI
```

`SONIOX_API_KEY`와 16kHz 모노 16비트 PCM 파일 경로인 `SORI_LIVE_PCM`을 지정하면 실제 Soniox 서버를 쓰는 테스트도 실행합니다.
