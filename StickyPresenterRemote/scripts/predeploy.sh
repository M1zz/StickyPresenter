#!/bin/bash
#
# 배포 전 검사 — 리모컨 앱(iPhone). 실패하면 0이 아닌 값으로 끝나 아카이브를 막는다.
#
# Release 컴파일만 본다. 단위 시험(StickyPresenterRemoteTests)은 시뮬레이터가 있어야 해서 여기서 돌리지 않는다
# — 개발 중 `xcodebuild test -scheme StickyPresenterRemote -destination 'platform=iOS Simulator,…'`. 배포는 Release 로 나가고, #if DEBUG 안에만 있는
# 코드를 밖에서 부르면 Debug 만 통과하고 Release 에서 깨진다. 서명은 끈다 — 서명은 DeployBar 의 아카이브가 한다.
#
# 규약 파일은 Mac 앱의 ../Shared/RemoteProtocol.swift 하나를 함께 컴파일한다(사본 없음).
# 새 필드는 옵셔널로만 더해 옛 버전과도 말이 통하게 한다.

set -euo pipefail
cd "$(dirname "$0")/.."

PROJECT="StickyPresenterRemote.xcodeproj"
SCHEME="StickyPresenterRemote"

echo "🔍 배포 전 검사 — $SCHEME (Release, iOS)"

# 버전이 Config/Version.xcconfig 한 곳에서 오는지 — project.yml 이나 Info.plist 에 숫자가 박히면 이 파일이 무시된다
if grep -nE '^\s*(MARKETING_VERSION|CURRENT_PROJECT_VERSION):' project.yml; then
  echo "❌ project.yml 에 버전 숫자가 있습니다 — Config/Version.xcconfig 로 옮기세요"; exit 1
fi

xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Release \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build -quiet

echo "✅ 배포 전 검사 통과"
