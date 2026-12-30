# Sori

Soniox 실시간 음성 인식으로 어느 앱에서나 받아쓰는 도구입니다.

## 구조

- `packages/SoriCore`: Soniox 연결, 재연결, 글자 조립, 글 다듬기, 설정, API 키 저장. macOS와 iOS가 함께 씁니다.
- `packages/SoriUI`: 목소리에 반응하는 고리 파형, 글자 등장 효과, 유리 배경. macOS와 iOS가 함께 씁니다.
- `apps/macos`: 메뉴 막대 앱. 단축키, 마이크 녹음, 실시간 창, 붙여넣기를 맡습니다.
- `apps/ios`: 설정 앱 `Sori`와 받아쓰기 키보드 `SoriKeyboard`. 앱 그룹으로 용어와 API 키를 함께 씁니다.

마이크 녹음과 글자 입력은 플랫폼마다 다르므로 각 앱에 둡니다. 앱은 `DictationSession`에 16kHz 모노 16비트 PCM을 넘기고 이벤트를 받습니다.

연결이 끊기면 `DictationSession`은 Soniox가 확정하지 않은 음성부터 다시 보냅니다. 재시도에 모두 실패해도 음성을 메모리에 보관하므로 다시 시도할 수 있습니다.

iOS 키보드는 마이크를 직접 쓸 수 없어서 `WebMicrophone`이 보이지 않는 `WKWebView`에서 `getUserMedia`로 녹음합니다. 웹뷰는 키보드가 나타난 뒤에 만듭니다. Soniox가 확정한 글은 바로 입력창에 넣고, 확정 전 글은 키보드에만 보여 줍니다.

iOS는 키보드 프로세스를 다시 쓸 때 `UIApplicationDidEnterBackground`만 보내고 `UIApplicationWillEnterForeground`는 보내지 않습니다. 그대로 두면 SwiftUI 렌더러가 셰이더를 그리지 않으므로, 키보드가 나타날 때 `ForegroundSignal`이 빠진 알림을 보냅니다.

## 설치

### macOS

[최신 릴리스](https://github.com/ty91/sori/releases/latest)에서 DMG를 내려받아 Sori를 응용 프로그램 폴더로 옮깁니다. macOS 26 이상이 필요합니다.

새 버전은 하루에 한 번 확인해 자동으로 내려받습니다. 준비되면 메뉴에 "새 버전으로 재시작"이 나타나고, 누르지 않아도 Sori를 종료할 때 설치됩니다.

소스에서 바로 설치하려면 키체인에 Developer ID Application 인증서가 있는 상태에서 실행합니다.

```sh
./scripts/install-macos.sh
```

Sori를 실행한 상태에서 다시 열면 설정 창이 뜹니다. API 키는 설정 창에서 입력합니다. `SORI_API_KEY`(Soniox)와 `SORI_CLAUDE_API_KEY`(Claude) 환경 변수를 주고 앱을 실행해도 키체인에 저장됩니다.

### iOS

아이폰을 연결하고 실행합니다. iOS 26 이상이 필요합니다.

```sh
xcodebuild -project apps/ios/Sori.xcodeproj -scheme Sori -destination "id=<UDID>" -derivedDataPath build/ios-device -allowProvisioningUpdates build
xcrun devicectl device install app --device <UDID> build/ios-device/Build/Products/Debug-iphoneos/Sori.app
```

Sori 앱에서 마이크를 허용하고 API 키를 입력한 뒤, 설정의 일반 → 키보드 → 키보드에서 Sori를 추가하고 전체 접근을 켭니다.

디버그 빌드는 받아쓰기 시각, 길이, 음량, 글자 수를 앱 그룹의 `Library/Caches/trace.log`에 기록합니다. 받아쓴 글은 기록하지 않습니다. 시뮬레이터의 웹뷰는 실제 마이크 대신 시험음을 주므로 음성 인식은 실기기에서 확인합니다.

## 사용

### macOS

- `⌘ ⌘`: `⌘`를 두 번 누르면 시작하고 다시 두 번 누르면 글을 넣고 끝납니다. 두 번째에 누르고 있으면 떼는 순간 끝납니다. 손쉬운 사용 권한이 필요합니다.
- `Enter`: 받아쓰는 동안 누르면 글을 넣고 엔터까지 누릅니다.
- 설정의 "단축키로 끝내면"을 "엔터까지"로 바꾸면 두 키의 역할이 바뀝니다. 단축키는 엔터까지 누르고 `Enter`는 글만 넣습니다.
- 설정 창 가운데의 키캡을 누르고 새 단축키를 누르면 바뀝니다. `⌃⌥D` 같은 조합키, 한 키를 두 번 누르는 방식, `fn` 한 번을 쓸 수 있습니다. 조합키는 손쉬운 사용 권한 없이도 됩니다.
- `Esc`: 취소합니다. 그때까지 받아쓴 글은 메뉴의 "마지막 받아쓰기 복사"에 남습니다.

글자를 커서 위치에 넣으려면 손쉬운 사용 권한이 필요합니다. 권한이 없으면 클립보드에 복사합니다.

### iOS

고리를 누르면 시작하고 다시 누르면 끝납니다.

### 다듬기

macOS 앱의 설정에서 "Claude Haiku로 다듬기"를 켜고 Claude API 키를 넣으면, 글을 넣기 전에 군말과 되풀이한 말, 말하다 고친 부분을 지웁니다. 말투와 단어는 그대로 둡니다. 받아쓴 글과 용어 목록이 Anthropic API로 전송됩니다.

시간 안에 다듬지 못하거나 오류가 나면 원문을 넣습니다. 메뉴의 "마지막 받아쓰기 복사"는 항상 원문을 복사합니다.

## 릴리스

`apps/macos/Config.xcconfig`의 `MARKETING_VERSION`을 올려 커밋한 뒤 같은 버전의 태그를 푸시합니다.

```sh
git tag v0.2.0
git push origin v0.2.0
```

GitHub Actions가 Mac mini의 셀프 호스티드 러너 `mini-sori`에서 테스트, 서명, 공증을 거쳐 DMG와 Sparkle 업데이트 목록을 GitHub Releases에 올립니다. 필요한 비밀 값은 GitHub의 `release` 환경에 있고, 원본은 1Password `agents` 볼트의 `sori-developer-id-application`, `sori-notarization`, `sori-sparkle-signing-key`에 있습니다.

## 테스트

```sh
swift test --package-path packages/SoriCore
swift test --package-path packages/SoriUI
```

`SONIOX_API_KEY`와 16kHz 모노 16비트 PCM 파일 경로인 `SORI_LIVE_PCM`을 지정하면 실제 Soniox 서버를 쓰는 테스트도 실행합니다. `CLAUDE_API_KEY`를 지정하면 예문을 실제로 다듬고 걸린 시간과 결과를 출력합니다.
