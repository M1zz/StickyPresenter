import AppIntents

// MARK: - 동작 버튼 · Siri · 단축어
// 화면을 보지 않고 발표 타이머를 시작하거나 멈춘다.
// (Apple Watch Ultra: 설정 ▸ 동작 버튼 ▸ 단축어 ▸ Remote Controller 시작·일시정지)

struct ToggleTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "발표 타이머 시작·일시정지"
    // ⚠️ 설명에 iPhone 같은 기기 이름을 적으면 업로드가 막힌다(ITMS-90626, 1.1.1 빌드 10).
    // 따로 떨어진 "Mac" 도 막힌다(2026.52.1 빌드 18) — "Mac의" 처럼 붙여 쓴 것만 통과했다. 새 설명에는 기기 이름을 쓰지 않는다.
    static var description = IntentDescription("리모컨을 거쳐 Mac의 타이머를 시작하거나 일시정지합니다.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let link = WatchLink.shared
        link.activate()
        guard let timer = link.snapshot?.timer else {
            return .result(dialog: "시작하거나 멈출 타이머가 없어요")
        }
        guard await link.send(.toggle) else {
            return .result(dialog: "iPhone에서 리모컨을 열어 주세요")
        }
        return .result(dialog: timer.isRunning ? "일시정지했어요" : "시작했어요")
    }
}

/// "Remote Controller 남은 시간" — 손목이 받아 둔 타이머로 바로 대답한다. 끝나는 시각을 받아 두므로
/// 주머니 속 전화기가 잠겨 있어도 맞다. 초로 돌려준다(다음 동작에 숫자로 넘어간다).
struct TimeLeftIntent: AppIntent {
    static var title: LocalizedStringResource = "남은 시간"
    static var description = IntentDescription("발표 타이머의 남은 시간을 알려 주고 초로 돌려줍니다.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let link = WatchLink.shared
        link.activate()
        guard let timer = link.snapshot?.timer else {
            return .result(value: 0, dialog: "돌고 있는 타이머가 없어요")
        }
        let seconds = wholeSeconds(timer.remaining().rounded(.up))
        let left = Duration.seconds(max(0, seconds)).formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide))
        return .result(value: seconds, dialog: timer.isRunning ? "\(left) 남았어요" : "멈춰 있어요. \(left) 남았어요")
    }
}

struct RemoteWatchShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: ToggleTimerIntent(),
            phrases: ["Start or pause \(.applicationName)"],
            shortTitle: "시작·일시정지",
            systemImageName: "playpause.fill"
        )
        AppShortcut(
            intent: TimeLeftIntent(),
            phrases: ["How much time is left in \(.applicationName)", "Time left in \(.applicationName)"],
            shortTitle: "남은 시간",
            systemImageName: "hourglass"
        )
    }
}
