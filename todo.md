# StickyPresenter Todo

## 카메라 기법 (2026-12-31, LeeoKit 4.6.0)

- [x] 설정 · 로드맵 시트 뒤 화면에 피사계 심도, 온보딩 · 사용 가이드 넘김에 옆으로 돌리기, 요금제 창이 열릴 때 컷의 호흡
- [ ] 앱에서 눈으로 확인 (빌드만 확인했다). 발표 중 떠 있는 창(노트 · 타이머 · 대본)에는 넣지 않았다

## 손끝의 작은 연출 (2026-12-30, LeeoKit 4.5.0)

- [x] 읽을 수 없는 타이머 입력 · 로그인 시 실행 실패 · 복원 실패에 흔들림, 뽀모도로 회차 · 글자 수 · 글자 크기 · 대본 속도에 굴러 바뀌는 숫자
- [ ] 앱에서 눈으로 확인 (빌드만 확인했다)

## 유료 순간 고치기 (2026-12-28)

- [x] 노트 · 타이머 한도 페이월 문구에 돈을 내지 않고 이어 쓰는 길 한 줄씩 (24개 언어, `plan.reason.notes.note` · `plan.reason.timers.note`)
- [ ] 맥의 "리모컨 3번 체험" 과 리모컨 앱 요금제 표의 "연결 · 시작 · 멈춤 무료" 가 사용자에게 어긋나 보이는지 확인
- [ ] 릴리즈노트 2026.53.1 절: 이번 고침은 문구 한 줄이라 쓰지 않음. 다음 기능과 함께 쓸 때 넣기

## 타이머 위치 판 (2026-12-23)
- [x] 타이머 패널 아래의 작은 화면 그림(Pro). 누르거나 끌면 타이머가 그 자리로 간다. 여럿이면 판에서 눌러 고른다
- [x] 앱에서 확인: 클릭 · 끌기 자리 일치, 패널은 그대로, 타이머 둘 고르기
- [ ] 화면 두 대(노트북 + 빔프로젝터)에서 옆 화면으로 보내기 확인
- [ ] 프로젝트 파일을 xcodegen 으로 다시 만들면 AppIcon.icon 형식이 바뀐다(folder.iconcomposer.icon → wrapper.icon). 새 파일은 손으로 등록했다

## 끝난 타이머 10초 뒤 자동으로 닫기 (2026-12-23)
- [x] 설정 ▸ 일반의 스위치(Pro, 처음엔 꺼짐). 10초 안에 다시 시작하거나 시간을 더하면 닫지 않는다. 뽀모도로는 끝이 없어 해당 없음
- [x] 자동으로 닫힐 때는 만족도 질문 · Plus 안내를 띄우지 않는다
- [x] 앱에서 확인: 켜면 끝나고 10초 뒤 사라짐, 끄면 그대로, 10초 안에 다시 시작하면 그대로

## 화면 공유에서 노트 · 대본 숨기기 (2026-12-23, 단위 시험 67개 통과)
- [x] 스위치 하나(Pro): 메뉴 막대 항목과 대본 창의 눈 버튼이 같은 값을 바꾸고, 노트와 대본 창이 함께 화면 공유 · 녹화 · 캡처에서 빠진다. 타이머 창은 그대로 보인다
- [x] 앱의 실제 창으로 확인(macOS 27.0.1): 켜기 · 끄기 바로 반영, 다음 실행에도 기억, screencapture 에서 빠짐
- [x] macOS 27.0.1 에서 시험 창으로 확인: 실시간 스트림 · 한 장 캡처 · screencapture 셋 다 빠짐
- [ ] 앱의 실제 노트 · 대본 창을 Zoom · Meet 회의에서 확인
- [ ] macOS 15.4 ~ 26 에서는 찍힌다는 보고가 있다. 그 버전에서 확인

## 1.1.0 — 유료화 대비 안정성 · 기능 설명 · 숙성도 (2026-09-30 ~ 10-02)
- [x] 스티키 노트 저장·복원 (`NoteStore.swift`, 앱 컨테이너 `notes.json`) — 깨진 파일은 옆에 옮겨 두고 알림
- [x] 닫은 노트 다시 열기 (최근 20장, 메뉴) / 모두 지우기도 되살릴 수 있게
- [x] 크래시 수정: 새 노트 무작위 위치(작은 화면·화면 없음), `NSScreen.screens[0]`, 아주 긴 숫자 입력(Int 변환 트랩), 리모컨 addPreset 값 검증
- [x] 타이머 벽시계 기준(`TickClock`) + 도는 동안 App Nap 방지(`TimerActivity`)
- [x] 전역 단축키를 Carbon `RegisterEventHotKey` 로 (`GlobalHotKeys.swift`, 다른 세션이 작성) — 손쉬운 사용 권한 없이 Keynote 앞에서 동작
- [x] 사용 가이드 창(첫 실행 + 도움말 메뉴), 설정 창(⌘, · 로그인 시 실행 · 기본 색 · 버전), 타이머 입력 형식 안내, 버튼 툴팁·접근성 라벨
- [x] 카멜레온 화면 기록 권한 사전 설명
- [x] 텔레프롬프터: 설정 기억, 끝에서 멈춤, 재생 중에만 60Hz 틱
- [x] 단위 테스트 타겟 `StickyPresenterTests` (22개) + predeploy 게이트에 test 추가
- [ ] 서명된 빌드(샌드박스)에서 노트 저장·복원 손으로 확인 — 확인은 서명 없는 Debug 빌드로만 했다
- [ ] ⌘⌃ 단축키를 Keynote 전체 화면 앞에서 실제로 눌러 보기 (Carbon 방식, 손쉬운 사용 권한 없이)
- [ ] 로그인 시 실행 토글 → 로그아웃/로그인으로 확인
- [ ] 카멜레온 권한 안내 → 계속 / 시스템 설정 열기 / 건너뛰기 세 갈래
- [ ] 텔레프롬프터 끝에서 멈추는지, 거울 모드에서도 같은지
- [x] CHANGELOG · RELEASE_NOTES.md (1.1.0) · APPSTORE.md (ko·en-US) · 개인정보 처리방침(피드백·노트 저장 반영)
- [ ] **docs/privacy.html 은 main 에 합쳐 푸시해야 GitHub Pages 에 반영된다** — 1.1.0 출시 전에
- [ ] 메뉴 막대 스크린샷(04-menu-bar) 이 옛 메뉴다 (개발자에게 연락이 최상위). 새 메뉴로 다시 찍기
- [ ] App Store Connect 앱 개인정보 라벨: 피드백(메시지·연락처 선택 입력) 반영 여부 사람이 판단

## 기본 배경음악 담기 (2026-11-27)
- [x] 새로 설치하면 곡이 없던 문제 — 16곡이 개발 Mac 컨테이너에만 있었다. `BundledMusic/` (AAC 128k, 64MB) 을 폴더 참조로 번들
- [x] MusicLibrary: 기본 곡 + 사용자 폴더 합치기, 같은 이름은 사용자 쪽만
- [x] 음악 막대 ⋯ 메뉴 `음악 출처` (CC BY 4.0 출처 표시, 24개 언어)
- [ ] 새 사용자 계정 또는 컨테이너 비운 상태에서 서명 빌드로 재생 손으로 확인
- [ ] 앱 크기 64MB 증가 — 너무 크면 96k 로 다시 줄이기 (약 48MB)

## 진행 중
- [x] 1.0.9 (11) 버전 상향 — Mac 앱·위젯. 리모컨은 1.0.8 이후 바뀐 게 없어 1.0.8(1) 그대로.
  - CHANGELOG `[1.0.9]` 작성, 영문 App Store What's New 를 1.0.9 로 교체.
  - `[미출시]` 에 있던 다국어·배포 자료는 1.0.8(10) 커밋(3944788)에 이미 들어간 것이라 1.0.8 로 옮겼다.
- [ ] App Store Connect 한국어 What's New 에 CHANGELOG `[1.0.9]` 내용 넣기
- [ ] Archive · 업로드 (빌드 11)
- [x] 브랜치 정리 — main 에 합쳐진 `feat/timer-music-and-resize-fix` 를 로컬·원격 모두 삭제
- [x] macOS 27 에서 타이머 창이 끌어지지 않던 문제 (`WindowDraggable`, TimerView.swift)
  - `isMovableByWindowBackground` 대신 SwiftUI `DragGesture` + `setFrameOrigin` (macOS 15+).
  - macOS 26 에서 배경 끌기를 끈 상태로 macOS 27 증상을 재현해 cliclick 합성 드래그로 확인:
    이동 1:1, 클릭만 했을 때 창 고정, 리사이즈 그립, "창으로 열기" 창의 이동과 닫기 버튼.
  - `performDrag` / `WindowDragGesture` / 투명 NSView 방식은 시도 후 버렸다 — 이유는 코드 주석.
- [x] macOS 27.0 (26A428) 에서 확인 (2026-09-18, cliclick 합성 드래그)
  - 수정 전 main: 위젯 창이 끌어도 전혀 움직이지 않는다 — 증상 재현.
  - 수정본: 위젯 창 · "창으로 열기" 창 모두 1:1 이동, Finder 가 앞에 있을 때 첫 클릭 끌기,
    제목표시줄 영역 끌기, 그립 리사이즈(수정 전과 같은 1:1), 끌기 직후 그립 잡기, 닫기 버튼.
  - 그립은 호버해야 생긴다 — 커서를 순간이동시켜 호버 없이 누르면 창이 끌린다 (합성 이벤트에서만).
- [ ] 실제 마우스·트랙패드로 한 번 더 손으로 확인
- [x] 타이머 닫기 버튼을 왼쪽 위로 (`WindowCloseButton`, TimerView.swift)
  - macOS 27 창 닫기 버튼과 같은 14pt 빨간 원, 버튼 호버 시 ×, 누르면 살짝 어두워짐.
  - 링 출발점(좌상단 대각선)에 올린다 — 200pt 에서 (15.5, 15.5) 로 macOS 닫기 버튼 중심 (16, 16) 과 같다.
  - 위젯 창에도 추가: 닫기 = 감추기 (패널 "보이기"로 복귀). "윈도우" 창은 창을 닫는다.
  - 확인: 위젯·윈도우 호버 시 표시, 클릭으로 닫힘/감춤, 버튼에서 시작한 끌기는 창을 옮기지 않음,
    그 옆 몸통 끌기는 1:1 이동, L(420pt) 크기에서 위치.
- [ ] 다크 · 카멜레온 테마에서 닫기 버튼 테두리(배경색 halo) 눈으로 확인
- [ ] (기존 문제) "창으로 열기" 창을 막 연 직후, 한 번도 클릭하지 않은 상태에서 그립을 누르면
  첫 클릭은 창 활성화에만 쓰이고 리사이즈가 안 된다. 수정 전 코드도 같다.
  `ResizeHandleNSView` 에 `acceptsFirstMouse` → true 를 주면 풀릴 것.
- [ ] (기존 문제) 아주 빠른 합성 이벤트에서 리사이즈 그립이 mouseUp 을 놓쳐 이후 마우스 이동에
  크기가 따라 바뀌는 경우가 있다. 수정 전 코드에서도 6번 중 4번 재현. 실제 마우스에서 보이면 손볼 것.
- [x] 한국어 · 영어 지역화 (Localizable.strings, en/ko)
  - 화면 문구는 `L("key")`(= `NSLocalizedString`) 또는 SwiftUI 리터럴로 통일.
    `L()` 은 `Shared/Localization.swift` 에 있고 앱·위젯이 함께 쓴다 (각자 자기 번들을 본다).
  - 문자열표는 `StickyPresenter/Resources/{en,ko}.lproj/` 와 `Widget/Resources/{en,ko}.lproj/`.
    `InfoPlist.strings` 에 로컬 네트워크 권한 안내문도 언어별로 넣었다.
  - `project.yml` 에 `developmentLanguage: en` — knownRegions 는 xcodegen 이 lproj 에서 채운다.
  - **`.strings` 를 새로 추가하면 `xcodegen generate` 를 다시 돌릴 것** (변형 그룹이 안 생기면 번들에 안 들어간다).
  - 숫자·기호만 있는 문구(`+30s`, `24pt`, 입력 예시 `5:30 · 1h 20m`)는 일부러 번역하지 않았다.
- [x] App Store 스크린샷 (한국어·영어 각 4장) — `Screenshots/{ko,en}/`
  - 원본 창 캡처는 `Screenshots/raw/`, 합성기는 `Tools/MakeScreenshots.swift`.
    `swift Tools/MakeScreenshots.swift Screenshots/raw <출력폴더>` 로 문구·배치만 고쳐 다시 뽑을 수 있다.
  - 창 캡처는 `screencapture -o -l<windowid>` 로 **창 단위**로 떴다 — 전체 화면을 찍으면
    다른 앱 내용이 같이 들어간다.
  - 언어 전환은 `앱바이너리 -AppleLanguages '(ko)'` 로 실행. LSUIElement 앱이라
    `open -a` 대신 실행 파일을 직접 띄우는 편이 확실하다.
- [x] 문서 페이지 언어별 앵커 (`docs/{privacy,support,remote-privacy,remote}.html`)
  - 영어 카드 `id="en"`, 한국어 카드 `id="ko"` — App Store Connect 로케일별 URL 로 쓴다.
- [x] 영문 App Store 문구 — `AppStore/StickyPresenter.en-US.md`, `AppStore/StickyPresenterRemote.en-US.md`
  - 이름·부제·프로모션·키워드·설명·What's New. 필드별 글자 수 제한 안에 드는지 확인함.
  - 한국어판은 App Store Connect 에만 있다 — 문구를 고치면 두 로케일을 함께 볼 것.
- [x] 문서 페이지 영문 섹션의 페어링 설명 수정 (1.0.8 에서 한국어만 고쳐져 있었다)
  - `privacy/support/remote-privacy/remote.html` 영문에 "there is no pairing code" 가 남아 있었다.
    영문 개인정보 처리방침이 사실과 달랐던 것이라 네 파일 모두 네 자리 코드 방식으로 고쳤다.
- [x] 뽀모도로 타이머 (집중 ↔ 휴식 무한 반복) — 1.0.4
- [x] 타이머 시작/종료 시 앱 크래시 버그 분석 및 수정

## 배포 전 남은 일
- ⚠️ **리모컨 페어링은 Mac 앱과 리모컨 앱을 같은 릴리즈로 함께 올려야 한다.**
  새 Mac 앱은 신원(`PairingRequest`)이 없는 초대를 거절하므로, 옛 리모컨 앱(1.0.7 이하)은
  새 Mac 앱에 붙지 못한다. 한쪽만 심사를 통과해 먼저 나가면 그 사이 리모컨이 먹통이 된다.
  → 두 앱을 같이 제출하고, 승인 뒤 **같은 날 함께 출시**할 것.
- [ ] 페어링 실기기 확인 (계산이 아니라 손으로 해야 하는 항목)
  - Mac 두 대 + iPhone 두 대를 같은 Wi-Fi 에 두고 서로 엇갈려 붙지 않는지
  - 코드를 틀리게 넣었을 때 안내가 나오고, 맞게 넣으면 붙는지
  - 앱을 껐다 켜면 코드 없이 자동으로 붙는지 (짝 기억)
  - Mac 앱을 껐다 켜도 짝이 유지되는지 / `Forget Paired Remotes` 로 끊기는지
  - 리모컨 두 대가 한 Mac 에 동시에 붙는지
- ⚠️ **리모컨 앱은 iPhone 전용(`TARGETED_DEVICE_FAMILY: "1"`)으로 둘 것.**
  iPad(`"1,2"`)까지 넣으면 App Store 가 멀티태스킹을 위해 네 방향을 모두 지원하라며 거절한다
  ("you need to include all of the Portrait, PortraitUpsideDown, LandscapeLeft, LandscapeRight").
  세로 고정 리모컨에는 맞지 않는 요구라 iPhone 전용으로 되돌렸다. iPad 에서는 호환 모드로 실행된다.
  정식 iPad 지원을 하려면 네 방향을 모두 열고 가로 레이아웃을 확인해야 한다.
- ⚠️ 리모컨 plist 의 버전은 `$(MARKETING_VERSION)` / `$(CURRENT_PROJECT_VERSION)` 참조를 쓴다.
  값을 그대로 적으면 plist 가 이겨서 project.yml 의 버전 설정이 조용히 무시된다.
- ⚠️ **빌드 번호는 절대 되돌리지 말 것** — `CFBundleVersion` 은 `MARKETING_VERSION` 과 무관하게
  앱 전체에서 단조 증가해야 한다. 1.0.5 를 빌드 1로 올렸다가 업로드가 거절됐다
  ("must contain a higher version than that of the previously uploaded version [6]").
  1.0.4 가 6, 1.0.5 가 7, 1.0.6 이 **8**, 1.0.7 이 **9**. 그러므로 1.0.8 은 **10**, 다음 업로드는 11 이상.
  **마케팅 버전이 올라가도 예외는 없다** — 1.0.8 을 빌드 1 로 올렸다가 같은 사유로 또 거절당했다
  ("must contain a higher version than that of the previously uploaded version [9]").
  1.0.5 때와 같은 실수를 두 번 했으니, 다음부터는 마케팅 버전과 무관하게 직전 빌드 번호 + 1 로만 정할 것.
  올리기 전에 **원격 브랜치를 먼저 당겨** 마지막 버전 커밋을 확인할 것 — 로컬이 뒤처진 채로
  다음 번호를 계산하면 이미 쓴 번호를 다시 쓰게 된다. 실제로 1.0.6(8)을 못 본 채 8을
  다시 골랐다가 거절당했다 ("higher version than the previously uploaded version [8]").
  (리모컨 앱은 **규칙이 다르다** — iOS 는 마케팅 버전이 올라가면 빌드 번호를 1 로 되돌릴 수 있다.
   같은 마케팅 버전 안에서만 유일하면 된다. 1.0 이 2, 1.0.7 이 3, **1.0.8 은 1**.
   Mac 앱 규칙을 리모컨에 그대로 적용하지 말 것 — 둘의 빌드 번호는 서로 맞출 필요가 없다.)
  올릴 때는 `StickyPresenter/Info.plist` 와 `project.yml`(WidgetExtension) 두 곳을 함께.
- [ ] `v1.0.8` 태그 생성 (버전 상향·릴리즈 노트는 완료)
  - Mac 앱 **1.0.8 (10)** — `StickyPresenter/Info.plist` + `project.yml`(WidgetExtension) 두 곳, `xcodegen generate` 반영 완료.
    (빌드 1 로 먼저 올렸다가 거절당해 10 으로 정정함.)
    리모컨 앱 **1.0.8 (1)** — `StickyPresenterRemote/project.yml`, `xcodegen generate` 반영 완료.
    페어링 때문에 **두 앱을 같은 날 함께 출시**할 것.
  - Release 빌드로 산출물의 `CFBundleShortVersionString`/`CFBundleVersion` 을 직접 읽어 확인함 (앱 본체·위젯 익스텐션·리모컨 셋 다).
- [ ] `v1.0.7` 태그 생성 (버전 상향·릴리즈 노트는 완료)
  - Mac 앱 **1.0.7 (9)** — `StickyPresenter/Info.plist` + `project.yml`(WidgetExtension) 두 곳.
    리모컨 앱 **1.0.7 (3)** — `StickyPresenterRemote/project.yml`. 1.0.6 은 건너뛴다.
  - `project.yml` 을 고쳤으면 **`xcodegen generate` 를 두 프로젝트 모두** 돌려야 한다.
    안 돌리면 `.pbxproj` 에 옛 버전이 남아 빌드 산출물이 조용히 이전 버전으로 나온다.
  - Release 빌드로 산출물의 `CFBundleShortVersionString`/`CFBundleVersion` 을 직접 읽어 확인함
    (앱 본체·위젯 익스텐션·리모컨 셋 다).
- [ ] `v1.0.4` 태그 생성 (버전 상향·릴리즈 노트는 완료)
- [ ] 실제 앱에서 손으로 확인 (계산은 격리 하네스로 검증함)
  - 뽀모도로 구간 전환 (메뉴바 🍅 · ⌘⌃B · 입력창 `25/5`)
  - Window 창 우하단 모서리 드래그 감각 (아래 "리사이즈 감각" 항목의 기대 동작대로인지)
  - Window 창에서 신호등 버튼이 사라졌는지, 호버하면 우상단 X 로 닫히는지, ⌘W 도 되는지
- [ ] 배포본에 음원을 **번들할지** 결정
  - 현재 16곡은 로컬 앱 컨테이너에만 있음 — 리포지토리·앱 번들에는 없음
  - 전 곡 Kevin MacLeod / CC-BY 4.0 → 번들 시 앱 내 크레딧 표기 화면 필요 (`CREDITS.txt` 참고)
  - 번들하지 않는다면 첫 실행 안내(`README.txt`)만으로 충분한지 확인
- [ ] Xcode → Signing & Capabilities에서 **App Groups capability 추가** (앱·WidgetExtension 두 타겟 모두)
  - 현재 어떤 프로비저닝 프로필에도 `QGAQ3AY3R3.group.com.leeo.StickyPresenter`가 없음
  - 로컬 개발 실행은 되지만 **App Store 배포 서명은 실패**함
  - 포털에서 수동 등록하면 "already been used" 오류 — Xcode에서 추가할 것
- [ ] 알림 센터 위젯 실제 렌더링 확인 (코드/빌드는 검증했으나 화면 미확인)
- [ ] `v1.0.3` 태그 생성 (버전 상향·릴리즈 노트는 완료)

## 완료
- [x] 리모컨 앱 소개 페이지 · 개인정보 처리방침 (`docs/`)
  - `docs/remote.html`, `docs/remote-privacy.html` 신규. 기존 `style.css` 를 그대로 써서
    Mac 앱 페이지들과 같은 모양이다. 아이콘은 앱 아이콘을 512px 로 줄여 `docs/remote-icon.png`.
  - ⚠️ **`docs/privacy.html` 의 "네트워크 요청을 하지 않는다" 는 문장은 사실이 아니었다.**
    Mac 앱은 실행과 동시에 `_sp-timer` 를 로컬 네트워크에 광고한다 (끄는 설정도 없다).
    "인터넷 요청은 하지 않는다" 로 고치고 로컬 네트워크 항목을 새로 넣었다.
    리모컨 기능을 건드릴 때 이 페이지도 같이 봐야 한다.
  - 개인정보 처리방침에 **페어링 코드가 없다**는 점을 적었다. 같은 네트워크에서 리모컨 앱을
    켜면 누구나 붙어 타이머를 조작할 수 있다 — 심사에서 물을 수 있고, 숨길 일도 아니다.
  - `support.html` 에 `#remote` 앵커로 리모컨 문제 해결 섹션 추가 (앱의 `DisconnectedView`
    체크리스트와 같은 내용·같은 순서로 맞췄다. 한쪽만 고치면 안내가 어긋난다).
  - ⚠️ GitHub Pages 는 **main 브랜치의 `/docs`** 를 서비스한다. 지금 브랜치에만 있으면
    URL 이 404 다 — main 에 올라가야 열린다.
- [x] 리모컨 빈 화면의 프리셋 버튼이 "1…" 로 잘리던 것
  - 원인 둘. ① `ContentUnavailableView` 의 `actions` 슬롯은 폭을 좁게 잡는다
    (402pt 화면에서 230pt 남짓) — 거기에 버튼 4개를 넣었으니 여유가 없었다.
    ② `PresetRow` 가 4개를 **무조건 한 줄**에 놓고 `minimumScaleFactor(0.8)` 로만 버텼다.
    기본 글자 크기에서는 겨우 들어가서 안 보이다가, 글자 크기를 키우면 바로 잘린다.
  - 고침 ① 빈 화면을 `EmptyTimersView` 로 직접 짰다. 안내 문구까지 포함해 화면 폭을 다 쓴다.
  - 고침 ② `PresetRow` 를 `LazyVGrid(.adaptive(minimum:))` 로. 최소 폭을 `@ScaledMetric`
    으로 잡는 게 핵심 — 글자 크기를 따라 같이 커져서 기본이면 4개 한 줄,
    크게 키우면 2×2, 더 키우면 한 열로 저절로 접힌다. 고정값이면 큰 글자에서 또 잘린다.
    목록 아래 "새 타이머" 줄도 같은 뷰라 함께 고쳐졌다.
  - 빈 화면은 스크롤에 담되 화면 높이를 최소 높이로 줬다 — 들어갈 땐 가운데 정렬,
    넘칠 때만 스크롤. 큰 글자에서 프리셋이 한 열로 내려가면 화면보다 길어진다.
  - 시뮬레이터에서 기본 / accessibility-large / AX3XL 세 크기로 확인 (스크린샷).
- [x] 리모컨에서 Mac 타이머 창 **위치 옮기기** (미니 화면 드래그, 확장 디스플레이 포함)
  - 리모컨 각 타이머 행에 Mac 의 **화면 배치 전체**를 축소해 그린 판(`WidgetPositionPad`).
    안의 사각형을 끌거나 판을 톡 찍으면 그 자리로 위젯 창이 가고, 화면이 여러 대면 넘어간다.
    방향 버튼 대신 미니 화면을 쓴 이유: 발표 중에는 "슬라이드를 가리니 왼쪽 아래로",
    "빔프로젝터 쪽으로" 를 한 번에 끝내야 하고, 축소 배치면 어디로 갈지 **미리 보인다**.
  - ⚠️ 좌표 기준은 화면 한 대가 아니라 **데스크탑 전체**(모든 `visibleFrame` 의 union)다.
    한 대를 기준으로 잡으면 확장 디스플레이에서 옆 화면으로 넘어갈 방법이 아예 없어진다.
    값은 정규화(0~1) + 창 **중심** + y 는 **위에서 아래로**(iOS 관례) — `RemotePlacement` 규약.
  - ⚠️ AppKit(y 위로) ↔ 리모컨(y 아래로) 뒤집기는 `ScreenMap` **한 곳**에서만 한다.
    보고(`RemoteControlHost.placement`)와 적용(`NoteManager.moveWidget`)이 각자 뒤집으면
    부호 하나만 어긋나도 조용히 엇나간다.
  - 자르기는 **도착한 화면**의 `visibleFrame` 기준. 데스크탑 전체로 자르면 화면 크기가
    다를 때 생기는 빈 구석에 창이 놓여 아무 화면에도 안 보이게 된다.
    어느 화면에도 안 속하는 틈은 가장 가까운 화면으로 보낸다 — 리모컨도 **같은 규칙**을
    되풀이하되, 정규화 공간은 가로·세로 눈금이 달라 가로에 `aspect` 를 곱해 비교해야
    Mac 과 같은 화면을 고른다.
  - 드래그 중에는 Mac 이 보내오는 위치를 무시하고 손가락을 따라 그린다(`pending`).
    왕복을 기다리면 끈적하고, 손 떼자마자 비우면 마지막 상태 패킷 전 한 프레임 튄다.
    같은 자리를 되보고할 때까지 붙들되 **0.6초가 지나면 Mac 을 따른다** —
    Mac 이 다르게 판단했을 때 판이 영영 틀린 자리를 그리는 걸 막는 안전장치.
  - 전송은 20Hz 스로틀. 단 **손 뗄 때의 마지막 좌표는 스로틀 없이** 보낸다.
  - 감춰둔 위젯도 자리는 옮긴다(점선 표시). 다만 `orderFront` 는 하지 않는다 —
    위치를 옮겼다고 감춘 창이 튀어나오면 놀란다.
  - 좌표 산술은 격리 하네스로 검증(왕복·화면 넘나들기·틈에서의 화면 선택 일치·
    판이 그린 자리와 창의 실제 자리 차이 0). **두 기기로 손 확인은 아직**.
  - 남은 확인: 판이 리스트 행 안에 있어서 판 위에서 시작한 세로 스크롤이
    이동으로 잡힐 수 있다 (List 안 슬라이더와 같은 성격). 거슬리면 길게 눌러야 잡히게.
- [x] 퀵 프리셋을 각 타이머 행 안으로 (다른 시간으로 다시 쓰기)
  - 타이머가 **끝나면** 그 행 안에 `3m/5m/10m/15m` 줄이 나타난다. 누르면 새 타이머를 만들지 않고
    **그 타이머**의 목표 시간만 갈아끼우고 즉시 시작한다 (`TimerEntry.restart(seconds:name:)`).
    창 위치·크기·테마가 그대로 유지되는 것이 핵심 — 새로 만들면 다 초기화된다.
  - 같은 시간으로 다시 돌리는 건 기존 ▶ 버튼이 그대로 담당한다 (완료 상태에서 reset 후 시작).
  - 상단 `Quick Start` 줄은 **타이머가 하나도 없을 때만** 보인다. 타이머가 생기면
    새 타이머는 `Add Timer` 행이, 시간 교체는 각 행의 프리셋이 맡는다.
  - 세 군데에 흩어져 있던 프리셋 값·버튼 모양을 `TimerPresetStore` / `PresetButtonStyle` 로 통일.
- [x] 퀵 프리셋 값 직접 설정 (1~6개 가변)
  - 프리셋 줄 오른쪽 ✏︎(슬라이더) 버튼 → 팝오버에서 편집. Quick Start 줄과 Add Timer 펼친 줄 두 곳.
  - 입력은 **입력창과 같은 파서**(`parseTimerInput`) — "5:30 · 1h 20m · 45s · 10" 모두 통한다.
    옆에 해석 결과를 즉시 보여줘서 오타를 저장 후에 발견하지 않게 했다.
  - 저장은 UserDefaults `timer.quickPresets` 에 **원문 배열**로. 초로 환산해 저장하면
    "1h 20m" 이라고 적은 게 다시 열었을 때 "80m" 으로 바뀌어 보인다.
  - 고칠 때마다 즉시 저장 — "확인" 버튼을 두면 팝오버를 그냥 닫았을 때 방금 친 값이 날아간다.
  - 편집 중 해석 안 되는 칸은 목록에서 지우지 않고 들고만 있다가(`items`) 버튼을 그릴 때만
    걸러낸다(`usable`). 그래야 타이핑 도중 칸이 사라지지 않는다.
- [x] 종료 임박 시 붉은색 경고 (1.0.5)
  - 남은 시간이 임계값 이하로 떨어지면 링과 숫자가 붉게 바뀐다. 0.35초 페이드로 넘어간다.
  - 임계값은 **비율이 아니라 설정 시간대별 표**다. 5분 타이머의 10%(30초)와 1시간 타이머의
    10%(6분)는 체감이 전혀 다르고, 짧은 타이머일수록 훨씬 늦게 알려야 쓸모가 있다.
    | 설정 시간 | 경고 시작 |
    |---|---|
    | 5분 미만 | 마지막 10초 |
    | 10분 미만 | 마지막 1분 |
    | 30분 미만 | 마지막 2분 |
    | 1시간 미만 | 마지막 3분 |
    | 1시간 이상 | 마지막 5분 |
  - 경고는 **뽀모도로 구간색보다 우선**한다 — 휴식이 곧 끝난다는 것도 알아야 하기 때문.
    완료 색(이미 끝남)은 그대로 우선순위가 가장 높다.
  - 카멜레온 모드에서는 경고색도 `adapted()` 를 거쳐 대비가 확보된다.
  - 적용 범위는 타이머 창(`TimerWidgetView`). 목록 패널의 행은 그대로다.
- [x] 리모컨 미연결 화면에 원인 체크리스트 (1.0.5)
  - MultipeerConnectivity 는 실패해도 원인을 알려주지 않는다. 상태 문구만 띄우면 사용자가
    손댈 곳을 못 찾으므로, 실제로 걸리는 지점 5가지를 나열한다.
    Mac 앱 실행 여부(메뉴 막대 전용이라 켜져 있는지 헷갈림) / 같은 Wi-Fi / iPhone 로컬 네트워크
    권한 / Mac 로컬 네트워크 권한 / VPN. 설정 앱 바로 열기 버튼 포함.
  - 제목("Mac을 찾는 중")과 부제가 같은 말을 되풀이하지 않도록 상태별 부제를 따로 둔다.
  - 검증: iOS 쪽 서비스 타입을 임시로 어긋나게 만들어 실제 화면을 캡처해 확인한 뒤 원복했다.
- [x] iOS 리모컨 앱 아이콘 (1.0.5)
  - `StickyPresenterRemote/Sources/Assets.xcassets/AppIcon.appiconset/icon_1024.png`
  - 생성기를 `StickyPresenterRemote/MakeIcon.swift` 로 함께 커밋했다 (`swift MakeIcon.swift out.png`).
    Mac 아이콘 PNG에서 그라데이션 양 끝 색을 **직접 샘플링**하므로, Mac 아이콘 색이 바뀌면
    다시 돌리기만 하면 두 앱 색이 계속 맞는다. 현재 값은 위 #FFD95B → 아래 #FFB013.
  - 모티프는 앱의 새 정체성 — 둥근 사각형 진행 표시(트랙 + 절반 진행) + 우상단 1/4 점.
    Mac 아이콘은 시계라 형태가 겹치지 않으면서 같은 색으로 형제처럼 읽힌다.
  - iOS 아이콘은 정사각 **불투명** 이미지여야 한다(모서리 둥글리기는 시스템이 함) — alpha 없음 확인.
  - `project.yml` 에 `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon` 을 넣어야 재생성 후에도 유지된다.
- [x] 1/4 지점 통과 시각 피드백 (1.0.4~1.0.5)
  - 25/50/75% 를 지나는 순간 **진행 선이 사라지는 그 지점에 점이 튀었다가 사라진다**
    (튀어나옴 → 0.65초 유지 → 커지며 페이드아웃).
  - ⚠️ 점을 진행률과 같은 쪽(25%=우상단)에 찍으면 **틀리다.** 선은 `trim(from:0, to: 1-progress)`
    라 끝점이 경로를 거슬러 물러나므로, 진행 25% 일 때 선 끝은 경로의 75% 지점(좌하단)에 있다.
    같은 쪽에 찍으면 점만 시계방향, 선 끝은 반시계방향으로 돌아 어긋나 보인다.
    올바른 매핑: **25% → 좌하단, 50% → 우하단, 75% → 우상단.** 경로에서 trim 실측으로 일치 확인함.
  - 색은 **회색 계열**. 앰버를 썼더니 밝은 배경에서 대비를 맞추느라 명도가 낮아져 갈색이 됐다.
    무채색은 그 변질이 없다. 검정·흰색으로 튀지 않게 중간 회색에 가장 가까운 값을 고른다.
  - 꼭짓점 좌표는 모서리 호의 대각선 지점이라 각 변에서 `r × (1 − √2/2)` 안쪽.
  - 100%(4/4)는 기존 완료 펄스가 알리므로 제외. 초기화로 진행률이 줄면 조용히 기준만 되돌린다
    (되감을 때 몰아서 반짝이지 않도록). 이미 진행 중인 타이머를 다시 열 때도 `onAppear` 에서 맞춘다.
- [x] 뽀모도로가 카멜레온 대비 보장 밖에 있던 문제 (1.0.5)
  - 뽀모도로 위젯은 원래부터 `TimerWidgetView` **같은 파일·같은 뷰**를 쓰므로 윤곽선 진행 표시,
    1/4 점, S/M/L 은 자동으로 따라왔다. 문제는 **색**이었다.
  - 집중(토마토)·휴식(민트)·완료(빨강)는 고정값이라 카멜레온의 대비 보장을 우회했다.
    빨간 화면 위에서 집중 링이 통째로 묻힌다.
  - `ChameleonPalette.readable(_:)` 추가 — **색상(hue)은 유지하고 채도·명도만** 조정한다.
    보색으로 갈아치우면 "집중=붉은 계열, 휴식=초록 계열"이라는 뜻이 사라지기 때문.
  - 검증: 배경 3600개 조합 × 세 고정색 전부 미달 0, 최저 3.00:1.
- [x] iOS 리모컨 앱 (MultipeerConnectivity) — `StickyPresenterRemote/` (1.0.4)
  - **별도 Xcode 프로젝트**다. 기존 프로젝트는 파일 동기화 그룹을 안 쓰고 pbxproj 수동 편집이
    필요해서, iOS 타겟을 끼워 넣는 대신 `xcodegen`(`project.yml`)으로 새 프로젝트를 만들었다.
    수정 후에는 `cd StickyPresenterRemote && xcodegen generate` 를 다시 돌릴 것.
  - 프로토콜은 `Shared/RemoteProtocol.swift`. 리모컨(StickyPresenterRemote)도 이 파일 하나를 함께 컴파일한다 (2026-12-07 사본 없앰)
    (복사본을 두면 한쪽만 고쳤을 때 디코딩이 조용히 깨진다).
  - Mac = 광고자(`RemoteControlHost`), iOS = 탐색자(`RemoteClient`). 초대는 자동 수락 —
    발표 직전에 수락 다이얼로그를 띄우면 오히려 방해가 된다.
  - 상태는 1초마다 **전체**를 `.unreliable` 로 브로드캐스트. 델타 동기화는 복잡도만 늘고,
    패킷을 놓쳐도 다음 초에 저절로 복구된다. 명령은 재전송이 없으므로 `.reliable`.
  - 지원 명령: 재생/일시정지, ±30s, 초기화, 크기 S/M/L, 테마 순환, 감추기/표시, 정렬, 삭제,
    프리셋 추가(3m/5m/10m/15m).
  - **권한 설정이 핵심** — 빠지면 상대를 아예 못 찾는다
    - macOS entitlements: `network.client`, `network.server` 추가함
    - 양쪽 Info.plist: `NSBonjourServices` (`_sp-timer._tcp` / `._udp`), `NSLocalNetworkUsageDescription`
    - 서비스 타입 `sp-timer` 는 1~15자·소문자/숫자/하이픈 제약을 지킨 값
  - [x] **연결 확인 완료** — iOS 시뮬레이터 ↔ Mac 앱이 정상 동작한다(시뮬레이터가 호스트
        네트워크를 공유하므로 MultipeerConnectivity 가 그대로 붙는다). 타이머 목록·남은 시간이
        실시간으로 흐르고 명령도 반영된다. 앱 이름은 **Remote Controller**.
  - [ ] iPhone 실기기 확인은 아직 — Wi-Fi 환경이 다르므로 발표 전 한 번은 실기기로 볼 것
  - [ ] 리모컨 앱 서명·번들ID(`com.leeo.StickyPresenter.Remote`) 배포 계획 미정
- [x] 타이머 창 프리셋 크기 S/M/L (1.0.4)
  - `WidgetSize` (S 200 / M 300 / L 420pt). 타이머 행 3번째 줄에 세그먼트 버튼으로 배치
  - `NoteManager.setWidgetSize(_:for:)` — **좌상단 고정**으로 모서리 드래그와 같은 기준.
    위젯 창과 (열려 있으면) 제목 있는 창을 함께 맞춘다
  - 모서리 드래그로 직접 조절하면 `entry.widgetSize` 와 어긋날 수 있다. 그때 S/M/L 은
    "그 크기로 되돌리는" 버튼으로 동작한다 — 의도된 것
- [x] 카멜레온 모드 — 창 뒤 화면색을 읽어 배경으로, 나머지는 보색으로 (1.0.4)
  - `StickyPresenter/Chameleon.swift` 신규. `WidgetTheme` 에 `.chameleon` 추가
    (테마 버튼 순환: 시스템 → 라이트 → 다크 → 카멜레온, 아이콘 `eyedropper.halffull`)
  - ScreenCaptureKit `SCScreenshotManager.captureImage` 로 0.9초마다 창 영역만 캡처 →
    24×24 로 받아 1×1 로 그려 평균색 추출 → 배경색, 링·글자는 그 **보색**
  - 보색 계산의 함정 둘
    - 색상환 반대편만 쓰면 명도가 비슷할 때 글자가 안 읽힘 → 명도를 배경 반대쪽 끝으로 밀고 채도 확보
    - 무채색(흰 문서·검은 배경) 위에서는 보색이 무의미 → 명암 대비(흰/검)로 폴백
  - **피드백 루프 주의**: `SCContentFilter(display:excludingWindows:)` 에 자기 자신을 포함한
    타이머 창 전부(`NoteManager.allTimerWindows()`)를 넣어야 한다. 빠뜨리면 자기가 칠한 색을
    다시 읽어 칠해 색이 발산한다.
  - **화면 기록 권한 필요.** 첫 전환 시 `CGRequestScreenCaptureAccess()` 로 프롬프트.
    허용 후 앱 재시작해야 실제 캡처됨. 권한 없으면 조용히 실패하고 기존 테마로 그림.
  - [ ] App Store 심사 시 화면 기록 권한 사용 사유 설명 필요할 수 있음 — 배포 전 확인
  - [ ] 새 파일은 `project.pbxproj` 에 수동 등록했음(동기화 그룹 아님). 이후 파일 추가 시 동일하게 처리
- [x] 타이머 창 리사이즈 재작업 (1.0.4)
  - 대상: Timers → `3m`/`5m` 등을 누르면 뜨는 **테두리 없는 정사각형 타이머 창** (`showTimerWidget`).
    알림센터 위젯(`WidgetExtension`)이 아니다. 그립은 우하단.
  - 확정된 동작
    - 항상 정사각형 (`aspect`를 현재 크기에서 유도하지 않고 `1`로 고정 → 어긋나도 자동 복귀)
    - 크기는 **마우스 세로 이동량에만** 비례. 가로 드래그는 크기를 바꾸지 않는다(의도된 동작)
    - **좌상단 고정** — 우하단을 끌면 좌상단이 제자리 (표준 리사이즈 동작)
    - **`ResizeHandleNSView.resizeGain` = 1.0** — 아래로 100 끌면 100 자람. 속도는 이 상수만 조정
      (1.0 → 0.5 → 0.25 → 0.4 → 0.45 → 0.6 → 다시 1.0 에서 확정)
    - 1.0 이 기준점인 이유: 마우스 좌표는 pt 단위인데 Retina는 1pt = 2px 라, 0.6 이면 커서가
      화면에서 100px 움직일 때 창은 60px 만 자라 "손보다 덜 따라온다"고 느껴진다.
      1.0 이면 화면상 커서 이동 픽셀 수와 창이 자라는 픽셀 수가 일치한다.
  - 수정한 실제 결함
    - `mouseDownCanMoveWindow`를 `false`로 override. 투명 NSView는 기본 `true`라
      `isMovableByWindowBackground` 창에서 AppKit이 그립 클릭까지 "창 끌기"로 가져갈 수 있었다.
      → 리사이즈 대신(또는 동시에) 창이 이동하던 원인으로 추정
    - 그립 히트 영역 33×33 → 48×48 (빗나가면 창 이동이 되어버림)
    - 위젯 창 `NSHostingView.sizingOptions = []` — 제목 있는 창에만 있고 빠져 있던 것
  - 실측 기록 (임시 NSLog 계측, 커밋 전 제거함)
    - `마우스Δy=75.3 → 크기 200→276 (1.01배)`, 놓은 뒤 1초까지 크기 변화 없음
    - 좌상단: 크기 200→276 동안 `(952.0, 902.0)` 유지, 밀림 `x=0.0 y=0.0`
    - → 계산 자체에는 버그가 없었고, 체감 문제(증가 속도)와 AppKit 창 끌기 개입이 원인
  - 알려진 특성(버그 아님): 좌상단 고정 + 정사각형이면 우하단 그립은 45° 대각선으로 움직여서,
    마우스를 45°보다 가파르게 끌면 그립이 마우스를 앞지른다. 우상단 고정으로 바꾸면 사라지지만
    창이 왼쪽으로 퍼져 표준 동작에서 벗어나므로 기각(시도 후 되돌림).
  - 기각한 대안: 정사영(= macOS 네이티브 방식), 주축 선택,
    `.resizable`+`contentAspectRatio` 로 AppKit 위임(잡는 영역이 가장자리 ~5px 띠)
  - [ ] **`mouseDownCanMoveWindow` 수정 효과는 아직 사용자 확인 전** — 다음 실행 때 검증할 것
- [x] Window 창 모서리 리사이즈가 마우스보다 크게 자라던 문제 (1.0.4)
  - 원인 (1) `ResizeHandleNSView`가 **창 프레임** 기준으로 비율을 잡음 — 제목표시줄(32pt)이 섞여
    aspect가 200/232=0.862가 되고, 대각선으로 100 끌면 콘텐츠가 92×107로 자람 (세로 +6.8% 초과)
  - 원인 (2) `contentAspectRatio 1:1`이 그 어긋난 콘텐츠를 다시 정사각형으로 늘려 초과분이 가로까지 전파
  - 원인 (3) `.resizable` 이 AppKit 자체 리사이즈 띠를 그립 위에 겹쳐 설치 (위젯 창에서 고쳤던 것과 동일)
  - 수정: 핸들을 `contentRect(forFrameRect:)` / `frameRect(forContentRect:)` 기준으로 계산,
    presentation 창에서 `.resizable` 과 `contentAspectRatio` 제거. 테두리 없는 위젯은 chrome=0이라 동작 동일
- [x] 뽀모도로 타이머 (1.0.4)
  - 타이머 패널 UI에는 넣지 않음 — 진입점은 메뉴바 🍅 Pomodoro(⌘⌃B)와 `25/5` 입력 두 가지
  - `TimerView.swift` — `PomodoroPhase`(focus/rest), `PomodoroConfig`(집중·휴식 길이)
  - `TimerEntry.pomodoro`가 있으면 구간이 끝나도 ticker를 멈추지 않고 `advancePomodoroPhase`로 반대 구간 전환 → 무한 반복
    `isRunning`이 계속 true라 배경음악도 끊기지 않음 (`syncWithTimers` 호출 불필요)
  - `isFinished`는 뽀모도로에서 항상 false — 완료 빨간 테두리·완료음이 뜨지 않게. 대신 구간 전환음(Submarine/Glass) 2회
  - 입력 `25/5` → `parsePomodoroInput` (슬래시 양쪽을 기존 `parseTimerInput`으로 해석)
  - 구간 색: 집중 토마토 / 휴식 민트 — 행 남은 시간·위젯 링·배지에 공통 적용, `#n` 사이클 표시
  - 메뉴바 `🍅 Pomodoro (25/5)` + ⌘⌃B(keyCode 11), `NoteManager.startPomodoro(_:)`
  - 알림 센터 위젯 스냅샷 이름은 `displayName`(예: `25m/5m · Focus`)
- [x] Mac 앱 아이콘을 리모컨(iOS) 아이콘과 같은 모티프로 교체
  - 타이머 위젯이 원형 → 둥근 사각형으로 바뀌면서 동그란 시계 아이콘이 앱과 어긋나 있었다
  - `Tools/MakeMacIcon.swift` 신설 — 리모컨의 `StickyPresenterRemote/MakeIcon.swift` 와 같은
    "둥근 사각형 진행 표시(절반) + 1/4 지점 점" 을 그린다. 비율(여백 0.205 / 모서리 0.235 / 획 0.078)도 동일
  - macOS 는 iOS 와 달리 앱이 직접 모서리를 깎고 여백을 둬야 하므로, 옛 아이콘에서 실측한
    몸통 840/1024 · 모서리 반지름 0.2214 를 그대로 유지 (독에서 형제 앱들과 크기가 어긋나지 않게)
  - 축소본이 아니라 16 … 1024 각 크기를 직접 렌더링
  - 그라데이션(#FFDB5E → #FFAE10)은 옛 아이콘 값 그대로. 리모컨 생성기가 이 파일 결과에서
    색을 다시 샘플링하는 구조라, 재생성해 보니 리모컨 아이콘은 바이트 단위로 동일 (연쇄 안정)
  - `docs/icon.png` (소개 페이지 아이콘) 도 512 판으로 갱신

- [x] 타이머 배경음악 (분위기별 파일 기반 플레이어)
  - `TimerMusic.swift` — `MusicMood`(집중/차분/재즈/활기), `MusicLibrary`, `MusicPlayer`, `MusicBar`
  - 음원은 번들하지 않고 앱 컨테이너 `Application Support/StickyPresenter/Music/<분위기>` 를 스캔
  - 첫 실행 시 폴더 4개 + `README.txt`(합법 출처 목록) 자동 생성. UI·안내문 전부 영어
  - 음원 확보: archive.org는 라이선스가 업로더 자기신고라 오표기(상업 음원)가 섞여 실패 → 폐기
    Incompetech(Kevin MacLeod, 전 곡 저작자 본인이 CC-BY 4.0 공개)로 교체해 분위기별 4곡씩 확보
  - 시작/정지는 0.8초 페이드, 곡 사이는 페이드 없이 이어 붙임 (`fadeGain` × `volume`)
  - "타이머와 함께 재생" — `setRunning`/`reset`/완료/`remove` 4곳에서 `syncWithTimers()` 호출
- [x] 위젯 모서리 리사이즈가 커서와 어긋나던 문제 (원인 2개)
  - (1) 계산: `max(candW/W, candH/H)` → 마우스 이동량을 비율 유지 직선에 정사영 (`ResizeHandleNSView`)
    한 축만 끌 때 반대 축이 과하게 늘어나던 현상, 축소가 둔하던 비대칭 해소
  - (2) 리사이저 중복: 위젯 창의 `.resizable` 이 AppKit 자체 리사이즈 띠를 우하단 그립 위에 겹쳐 설치.
    AppKit은 반대 모서리 고정 + `aspectRatio` 적용, 우리 핸들은 상단 고정 → **누른 지점에 따라 동작이 달랐음**
    · 위젯 창 styleMask 에서 `.resizable` 제거 (`createTimerWidgetWindow`)
    · 이제 무의미해진 `window.aspectRatio` 제거 — 비율은 핸들이 직접 유지
    · 그립과 창 모서리 사이 5pt 틈 제거 (`padding(5)` 삭제, frame 28→33, 그림만 안쪽으로)
      틈은 `isMovableByWindowBackground` 영역이라 누르면 리사이즈 대신 창이 끌려갔음
- [x] 타이머 완료 테두리를 깜빡임 후 완전히 지움 (`opacity 0.15 → 0`, 끝에 켜두던 처리 삭제)
- [x] Git 상태 정리 (stash pop 충돌 해소)
  - `project.pbxproj` 충돌 4곳 수동 병합: 원격 LeeoKit(2.6.0) + DevelopmentTeam 유지, Widget 타겟 추가분 보존
  - 정의 없이 참조만 남은 `Packages` 그룹 제거 (dangling reference)
  - 적용 완료된 `stash@{0}` 삭제, `AUTO_MERGE`/`REBASE_HEAD` 잔여 ref 정리
- [x] 타이머 완료 시 빨간 테두리 깜빡임을 5회로 제한
  - `repeatForever` → 취소 가능한 `Task` 기반 5회 루프 (`TimerWidgetView.updatePulse`)
  - 깜빡임 종료 후 테두리는 켜진 상태로 고정 (완료 상태는 계속 인지 가능)
  - `onDisappear`에서 펄스 Task 취소
- [x] Widget 익스텐션 빌드 오류 수정
  - `struct Widget: Widget` → `StickyPresenterWidget`, `struct WidgetBundle: WidgetBundle` → `StickyPresenterWidgetBundle` (WidgetKit 프로토콜명 충돌)
  - 위젯 번들 ID를 `com.leeo.StickyPresenter.Widget`으로 정정 (부모 앱 접두사 불일치)
- [x] 발표 타이머 알림 센터 위젯 구현
  - `Shared/` (TimerSnapshot, SharedTimerStore) — 앱·위젯 공용 App Group 계층
  - `WidgetSync` — 상태 변화 시점에만 기록. 초 단위 갱신은 위젯이 `endDate`로 자체 처리
  - 앱 종료 시 스냅샷 삭제 — 유령 카운트다운 방지
  - `project.yml`에 WidgetExtension 타겟 정의 (xcodegen 재생성 시 소실되던 문제 해결)
  - 위젯 배포 타겟 26.2 → 14.0 (앱 본체와 정렬)
- [x] 타이머 크래시 버그 수정
  - `@Published var name/targetSeconds/isWidgetHidden` → isInvalidated 가드로 교체
  - Combine 타이머를 isRunning=true일 때만 실행하도록 리팩터링
  - `addSeconds/addMinute/reset`에 isInvalidated 가드 추가
  - `toggleRunning()`이 `setRunning(_:)` 통해 동작하도록 통합
