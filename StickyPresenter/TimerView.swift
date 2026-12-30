import SwiftUI
import AppKit
import TipKit
import LeeoKit

// MARK: - Widget Size
/// 타이머 창 프리셋 크기. 모서리 드래그로 자유롭게 조절할 수도 있지만,
/// 발표 중에 정확히 같은 크기로 되돌리기는 어렵다. S/M/L 로 한 번에 맞춘다.
enum WidgetSize: String, CaseIterable {
    case small  = "S"
    case medium = "M"
    case large  = "L"

    /// 콘텐츠 한 변의 길이(pt). 창은 항상 정사각형이다.
    var side: CGFloat {
        switch self {
        case .small:  return 200   // 기본값 — 슬라이드 구석에 놓아도 안 거슬리는 크기
        case .medium: return 300
        case .large:  return 420   // 화면 공유·먼 거리에서 읽히는 크기
        }
    }
}

// MARK: - Quick Presets
/// 빠른 시작 프리셋 한 칸. 새 타이머를 만들 때도, 끝난 타이머를 다른 시간으로 다시 쓸 때도
/// 같은 목록을 쓴다 — 세 군데에 흩어져 있던 값을 여기 하나로 모았다.
///
/// `raw` 는 **사용자가 적은 원문 그대로**다("5:30", "1h 20m", "10").
/// 편집 중에는 해석되지 않는 값도 잠깐 들어올 수 있으므로, 지우지 않고 그대로 들고 있다가
/// 실제로 버튼을 그릴 때만 `isValid` 로 걸러낸다. 그래야 타이핑 도중 칸이 사라지지 않는다.
struct TimerPreset: Identifiable, Equatable {
    let id: UUID
    let raw: String
    let seconds: TimeInterval

    init(id: UUID = UUID(), raw: String) {
        self.id = id
        self.raw = raw
        // 입력창과 완전히 같은 파서를 쓴다 — 프리셋만 다른 문법을 배우게 하지 않는다.
        self.seconds = parseTimerInput(raw)
    }

    var isValid: Bool { seconds > 0 }
    /// 버튼에 찍히는 짧은 이름 (3m · 1:30 · 1h 20m …)
    var label: String { shortTimeLabel(seconds) }
}

// MARK: - Quick Preset Store
/// 프리셋 목록의 단일 출처. 값은 UserDefaults 에 **원문 배열**로 저장한다 —
/// 초로 환산해 저장하면 "1h 20m" 이라고 적은 걸 다시 열었을 때 "80m" 으로 바뀌어 보인다.
final class TimerPresetStore: ObservableObject {
    static let shared = TimerPresetStore()

    /// 버튼이 가로로 균등 분배되므로 6개까지가 읽히는 한계다.
    static let maxCount = 6
    /// 최소 1개 — 프리셋 줄 자체가 사라지면 다시 만들 방법이 없어진다.
    static let minCount = 1
    static let defaults = ["3m", "5m", "10m", "15m"]

    /// 편집 원문까지 그대로 담는 목록 (빈 칸·오타 포함). 편집 화면이 보는 값.
    @Published private(set) var items: [TimerPreset] = []

    /// 실제로 버튼으로 나가는 프리셋 — 해석되지 않는 칸은 뺀다.
    var usable: [TimerPreset] { items.filter(\.isValid) }

    var canAdd: Bool { items.count < Self.maxCount }
    var canRemove: Bool { items.count > Self.minCount }

    private enum Keys { static let raws = "timer.quickPresets" }

    private init() {
        let saved = UserDefaults.standard.stringArray(forKey: Keys.raws) ?? []
        let raws = saved.isEmpty ? Self.defaults : Array(saved.prefix(Self.maxCount))
        items = raws.map { TimerPreset(raw: $0) }
    }

    func setRaw(_ raw: String, for id: UUID) {
        guard let i = items.firstIndex(where: { $0.id == id }), items[i].raw != raw else { return }
        items[i] = TimerPreset(id: id, raw: raw)
        save()
    }

    func add() {
        guard canAdd else { return }
        items.append(TimerPreset(raw: ""))
        save()
    }

    func remove(_ id: UUID) {
        guard canRemove else { return }
        items.removeAll { $0.id == id }
        save()
    }

    func restoreDefaults() {
        items = Self.defaults.map { TimerPreset(raw: $0) }
        save()
    }

    private func save() {
        UserDefaults.standard.set(items.map(\.raw), forKey: Keys.raws)
    }
}

// MARK: - Widget Theme
enum WidgetTheme: String, CaseIterable {
    case system     // 시스템 외형 따름
    case light      // 밝은 테마
    case dark       // 어두운(반전) 테마
    case chameleon  // 창 뒤 화면 색을 읽어 배경으로 쓰고, 나머지는 그 보색으로

    var icon: String {
        switch self {
        case .system:    return "circle.lefthalf.filled"
        case .light:     return "sun.max.fill"
        case .dark:      return "moon.fill"
        case .chameleon: return "eyedropper.halffull"
        }
    }

    /// 도움말 풍선에 찍히는 이름. `rawValue` 는 저장용 키라 지역화하지 않는다.
    var localizedName: String {
        switch self {
        case .system:    return L("theme.system")
        case .light:     return L("theme.light")
        case .dark:      return L("theme.dark")
        case .chameleon: return L("theme.chameleon")
        }
    }

    /// 순서대로 다음 테마 (칸과 상관없이).
    var cycled: WidgetTheme {
        switch self {
        case .system:    return .light
        case .light:     return .dark
        case .dark:      return .chameleon
        case .chameleon: return .system
        }
    }

    /// 넘기기 단추 · 리모컨이 고르는 다음 테마. 카멜레온은 Plus 에서 열려, 무료면 건너뛴다.
    var next: WidgetTheme {
        let next = cycled
        return next == .chameleon && !Gate.isOpen(.chameleon) ? next.cycled : next
    }
}

// MARK: - Timer Entry (Model)
class TimerEntry: ObservableObject, Identifiable {
    let id = UUID()

    // 모든 프로퍼티를 수동 willSet으로 관리 — invalidate() 이후 objectWillChange 발행을 전면 차단.
    // @Published는 isInvalidated 검사를 우회하므로 사용 금지.
    var name: String {
        willSet { if !isInvalidated { objectWillChange.send() } }
    }
    var targetSeconds: TimeInterval {
        willSet { if !isInvalidated { objectWillChange.send() } }
    }
    var isWidgetHidden: Bool = false {
        willSet { if !isInvalidated { objectWillChange.send() } }
    }
    // 패널 행 hover 시 위젯에 점선 테두리를 띄워 위치를 알려줌
    var isLocating: Bool = false {
        willSet { if !isInvalidated { objectWillChange.send() } }
    }
    // 위젯 테마 (시스템 / 라이트 / 다크 반전 / 카멜레온)
    var theme: WidgetTheme = .system {
        willSet { if !isInvalidated { objectWillChange.send() } }
    }
    /// 마지막으로 고른 프리셋 크기. 모서리 드래그로 직접 조절하면 이 값과 어긋날 수 있고,
    /// 그때는 S/M/L 버튼이 "그 크기로 되돌리는" 역할을 한다.
    var widgetSize: WidgetSize = .small {
        willSet { if !isInvalidated { objectWillChange.send() } }
    }
    /// 뽀모도로 설정. nil이면 한 번 울리고 끝나는 일반 타이머.
    var pomodoro: PomodoroConfig? {
        willSet { if !isInvalidated { objectWillChange.send() } }
    }
    /// 현재 구간(집중/휴식). 일반 타이머에서는 쓰이지 않는다.
    private(set) var phase: PomodoroPhase = .focus {
        willSet { if !isInvalidated { objectWillChange.send() } }
    }
    /// 지금까지 끝낸 집중 구간 수 — 몇 번째 뽀모도로인지 표시용.
    private(set) var completedFocusCount: Int = 0 {
        willSet { if !isInvalidated { objectWillChange.send() } }
    }

    weak var widgetPanel: NSWindow?

    private(set) var elapsed: TimeInterval = 0 {
        willSet { if !isInvalidated { objectWillChange.send() } }
    }
    private(set) var isRunning: Bool = false {
        willSet { if !isInvalidated { objectWillChange.send() } }
    }

    private(set) var isInvalidated = false
    /// 다 돌아 끝난 때. 자동으로 닫기가 "그때 끝난 그대로인가" 를 가리는 데 쓴다.
    private(set) var finishedAt: Date?
    var onFinish: (() -> Void)?

    // Foundation Timer 사용 — Combine Timer는 cancel() 이후에도 이미 RunLoop 콜백 큐에
    // 들어간 이벤트가 Combine subscriber 목록을 순회할 수 있어,
    // SwiftUI가 @ObservedObject 구독을 해제하는 타이밍과 충돌 시 crash 발생.
    // Foundation Timer.invalidate()는 RunLoop에서 즉시 동기적으로 제거되므로 안전함.
    private var ticker: Foundation.Timer?
    /// 틱 사이에 실제로 흐른 시간을 세는 벽시계. 실행 중일 때만 의미가 있다.
    private var clock = TickClock()

    init(name: String, targetSeconds: TimeInterval, pomodoro: PomodoroConfig? = nil) {
        self.name = name
        self.targetSeconds = targetSeconds
        self.pomodoro = pomodoro
    }

    var isPomodoro: Bool { pomodoro != nil }

    /// 시간 셈은 `Countdown` 이 한다 (→ TimerCore.swift, 테스트가 직접 검사한다).
    private var countdown: Countdown { Countdown(target: targetSeconds, elapsed: elapsed) }

    var remaining: TimeInterval { countdown.remaining }
    /// 뽀모도로는 구간이 끝나도 곧바로 다음 구간으로 넘어가므로 "완료" 상태가 없다.
    var isFinished: Bool { !isPomodoro && countdown.isFinished }
    /// 끝이 다가와 붉게 바뀌는 구간인가. 뽀모도로도 구간이 끝나기 전에 붉어진다.
    var isWarning: Bool { countdown.isWarning }
    var progress: Double { min(1.0, elapsed / max(1, targetSeconds)) }

    /// 위젯·창 제목에 쓰는 이름. 뽀모도로는 현재 구간을 함께 보여준다.
    var displayName: String {
        guard isPomodoro else { return name }
        return name.isEmpty ? phase.title : "\(name) · \(phase.title)"
    }

    /// 몇 번째 집중 구간인지 (휴식 중이면 방금 끝낸 집중 번호)
    var cycleNumber: Int {
        phase == .focus ? completedFocusCount + 1 : max(1, completedFocusCount)
    }

    func addSeconds(_ s: TimeInterval = 30) {
        guard !isInvalidated else { return }
        targetSeconds = min(targetSeconds + s, maxTimerSeconds)
        WidgetSync.refresh()
    }

    func subtractSeconds(_ s: TimeInterval = 30) {
        guard !isInvalidated else { return }
        elapsed = min(elapsed + s, targetSeconds)
        WidgetSync.refresh()
    }

    func addMinute() {
        guard !isInvalidated else { return }
        targetSeconds = min(targetSeconds + 60, maxTimerSeconds)
        WidgetSync.refresh()
    }

    /// 이미 끝난(혹은 쓰고 있던) 타이머를 **다른 시간으로 다시 쓴다**.
    /// 새 타이머를 만들지 않고 이 타이머의 목표 시간만 갈아끼우고 즉시 시작한다 —
    /// 창 위치·크기·테마를 그대로 둔 채 시간만 바꾸고 싶을 때가 대부분이기 때문.
    func restart(seconds: TimeInterval, name newName: String? = nil) {
        guard !isInvalidated else { return }
        stopTicker()
        isRunning = false
        // 프리셋으로 다시 쓰면 한 번 울리고 끝나는 일반 타이머가 된다.
        pomodoro = nil
        elapsed = 0
        targetSeconds = min(max(1, seconds), maxTimerSeconds)
        if let newName { name = newName }
        setRunning(true)   // 내부에서 WidgetSync·MusicPlayer 동기화까지 처리
    }

    func reset() {
        guard !isInvalidated else { return }
        stopTicker()
        isRunning = false
        elapsed = 0
        // 뽀모도로는 첫 집중 구간부터 다시 — 사이클 수도 0으로 되돌린다.
        if let config = pomodoro {
            phase = .focus
            completedFocusCount = 0
            targetSeconds = config.seconds(for: .focus)
        }
        WidgetSync.refresh()
        MusicPlayer.shared.syncWithTimers()
    }

    func setRunning(_ value: Bool) {
        guard !isInvalidated, value != isRunning else { return }
        isRunning = value
        if value { startTicker() } else { stopTicker() }
        WidgetSync.refresh()
        MusicPlayer.shared.syncWithTimers()
    }

    func toggleRunning() {
        setRunning(!isRunning)
    }

    // MARK: - Internal ticker lifecycle

    private func startTicker() {
        guard ticker == nil else { return }
        clock = TickClock()
        // Timer(timeInterval:repeats:block:)으로 생성 후 .common 모드로 직접 등록.
        // .common은 UI 인터랙션 중에도 타이머가 발화하도록 함.
        let t = Foundation.Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            guard let self, !self.isInvalidated else { return }
            // 1초씩 더하지 않고 실제로 흐른 초를 더한다 — 잠자기·메인 스레드 지연에도
            // 발표 타이머가 실제 시각에 맞춰 끝나도록 (TickClock 주석 참고).
            let passed = self.clock.consume()
            guard passed > 0 else { return }
            var countdown = self.countdown
            countdown.advance(by: passed)
            self.elapsed = countdown.elapsed
            guard countdown.isFinished else { return }

            // 뽀모도로는 멈추지 않는다 — 집중이 끝나면 휴식으로, 휴식이 끝나면 다시 집중으로.
            // 잠자기처럼 한 구간보다 길게 건너뛰었어도 한 구간만 넘긴다. 깨어난 사람이
            // 지금 어느 구간인지 따라갈 수 있어야 하고, 알림음이 연달아 쏟아지면 안 된다.
            if let config = self.pomodoro {
                self.advancePomodoroPhase(config)
                return
            }

            // invalidate()는 현재 콜백 내부에서 호출해도 안전 (Apple 문서 보장).
            self.stopTicker()
            self.isRunning = false
            self.finishedAt = Date()
            self.onFinish?()
            self.playFinishSound()   // 완료 청각 피드백 (위젯이 숨겨져 있어도 울림)
            LeeoEngagement.shared.registerSignificantEvent()   // 발표를 시간 안에 마쳤다 — 만족도 질문의 근거
            Purchases.recordFinishedTalk()   // '지금까지 5번 발표 시간을 지켰어요' 의 근거
            WidgetSync.refresh()     // 데스크톱 위젯을 "완료" 표시로 전환
            // 완료 차임이 배경음악에 묻히지 않도록 페이드아웃
            MusicPlayer.shared.syncWithTimers()
        }
        RunLoop.main.add(t, forMode: .common)
        ticker = t
    }

    private func stopTicker() {
        ticker?.invalidate()
        ticker = nil
    }

    /// 현재 구간을 끝내고 반대 구간으로 넘어간다.
    /// ticker는 멈추지 않으므로 사용자가 일시정지하거나 삭제할 때까지 무한히 반복된다.
    private func advancePomodoroPhase(_ config: PomodoroConfig) {
        if phase == .focus { completedFocusCount += 1 }
        phase = phase.next
        targetSeconds = config.seconds(for: phase)
        elapsed = 0
        playPhaseChangeSound(entering: phase)
        WidgetSync.refresh()
        // isRunning은 계속 true이므로 배경음악은 끊기지 않는다 (syncWithTimers 불필요).
    }

    /// 구간 전환 알림음 — 집중 시작과 휴식 시작을 다른 소리로 구분한다.
    private func playPhaseChangeSound(entering phase: PomodoroPhase) {
        let sound = phase == .focus ? "Submarine" : "Glass"
        for i in 0..<2 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.6) {
                NSSound(named: NSSound.Name(sound))?.play()
            }
        }
    }

    /// 완료 차임을 0.6초 간격으로 3회 재생해 주의를 끈다.
    private func playFinishSound() {
        for i in 0..<3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.6) {
                NSSound(named: NSSound.Name("Glass"))?.play()
            }
        }
    }

    /// 제거 전 호출: isInvalidated = true로 objectWillChange를 영구 차단하고
    /// Foundation Timer를 RunLoop에서 즉시 제거. 이후 어떤 프로퍼티 변경도
    /// SwiftUI 재렌더를 유발하지 않음.
    func invalidate() {
        isInvalidated = true
        stopTicker()
    }
}

// MARK: - Timer List Manager
class TimerListManager: ObservableObject {
    @Published var entries: [TimerEntry] = []
    /// 끝난 타이머를 지운 횟수 — 발표를 마치고 정리한 때. 만족도 질문을 이때 한다 (TimerListView).
    @Published private(set) var finishedTimersClosed = 0
    /// 다른 앱이 넘긴 시간("20:00"). 입력 칸이 받아 채우고 비운다 (AppDelegate.application(_:open:)).
    @Published var handoffInput: String?
    var onAdd: ((TimerEntry) -> Void)?
    var onRemove: ((TimerEntry) -> Void)?

    /// 타이머를 띄운다. 무료 한도(2개)에 닿았으면 띄우지 않고 페이월을 연다 —
    /// 이미 도는 타이머는 그대로다. `offersPaywall` 이 false 면(리모컨) 조용히 받지 않는다.
    func add(_ entry: TimerEntry, offersPaywall: Bool = true) {
        guard Gate.admitsTimer(having: entries.count, offering: offersPaywall) else {
            entry.invalidate()   // 만들자마자 시작한 티커를 멈춘다
            return
        }
        entries.append(entry)
        entry.onFinish = { [weak self, weak entry] in
            if let entry { self?.closeAfterFinish(entry) }
        }
        onAdd?(entry)
        WidgetSync.refresh()
    }

    // MARK: 끝난 타이머 자동으로 닫기 (Pro, 설정에서 켠다)

    static let autoCloseKey = "timer.closesWhenFinished"
    static let autoCloseDelay: TimeInterval = 10

    /// 끝나고 10초 뒤에 닫는다. 그 사이 다시 시작했거나 시간을 더했으면 그대로 둔다.
    private func closeAfterFinish(_ entry: TimerEntry) {
        let finishedAt = entry.finishedAt
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.autoCloseDelay) { [weak self, weak entry] in
            guard let self, let entry, !entry.isInvalidated,
                  entry.isFinished, entry.finishedAt == finishedAt,
                  UserDefaults.standard.bool(forKey: Self.autoCloseKey), Gate.isOpen(.autoClose) else { return }
            remove(entry, byUser: false)
        }
    }

    /// `byUser` 가 false 면(자동으로 닫힘) 만족도 질문을 부르지 않는다 — 발표 직후라 청중이 화면을 보고 있을 수 있다.
    func remove(_ entry: TimerEntry, byUser: Bool = true) {
        // 타이머를 지금 즉시 중단 — async 대기 시간(최대 ~수 ms) 사이에
        // Foundation ticker가 발화해 objectWillChange 를 전송하면
        // SwiftUI 가 이미 해제 중인 @ObservedObject 구독자를 순회하다 crash.
        // isInvalidated = true 도 함께 세팅되므로 이후 어떤 프로퍼티 변경도 UI를 갱신하지 않음.
        let wasFinished = entry.isFinished
        entry.invalidate()

        // SwiftUI 버튼 액션 클로저가 살아있는 동안 window나 entries를 건드리면
        // 뷰 계층이 해제되면서 crash — 다음 런루프로 미룸
        DispatchQueue.main.async {
            self.onRemove?(entry)
            self.entries.removeAll { $0.id == entry.id }
            if wasFinished, byUser { self.finishedTimersClosed += 1 }
            WidgetSync.refresh()
            MusicPlayer.shared.syncWithTimers()
        }
    }
}

// MARK: - Timer List View (main panel)
struct TimerListView: View {
    @ObservedObject var manager: TimerListManager
    @ObservedObject private var presetStore = TimerPresetStore.shared
    @ObservedObject private var purchases = Purchases.shared
    @State private var inputText = ""
    @State private var showInputHelp = false
    @FocusState private var focused: Bool
    @State private var showReviewGate = false
    /// 읽을 수 없는 입력으로 Return 을 누른 횟수 — 입력 칸을 살짝 흔든다.
    @State private var rejectedInputs = 0
    private let pomodoroTip = PomodoroInputTip()

    private var parsedSeconds: TimeInterval {
        parseTimerInput(inputText.trimmingCharacters(in: .whitespaces))
    }

    /// "25/5" 처럼 슬래시가 들어간 입력은 뽀모도로로 해석한다.
    private var parsedPomodoro: PomodoroConfig? {
        parsePomodoroInput(inputText.trimmingCharacters(in: .whitespaces))
    }

    private var hasValidInput: Bool { parsedSeconds > 0 || parsedPomodoro != nil }

    private var previewText: String? {
        guard !inputText.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        if let p = parsedPomodoro {
            return L("preview.pomodoro", formatPreviewTime(p.focusSeconds), formatPreviewTime(p.breakSeconds))
        }
        guard parsedSeconds > 0 else { return nil }
        return L("preview.duration", formatPreviewTime(parsedSeconds))
    }

    private func formatPreviewTime(_ t: TimeInterval) -> String {
        let h = Int(t) / 3600
        let m = (Int(t) % 3600) / 60
        let s = Int(t) % 60
        var parts: [String] = []
        if h > 0 { parts.append(L("unit.hr", h)) }
        if m > 0 { parts.append(L("unit.min", m)) }
        if s > 0 { parts.append(L("unit.sec", s)) }
        return parts.isEmpty ? L("unit.zeroSec") : parts.joined(separator: " ")
    }

    var body: some View {
        VStack(spacing: 0) {
            // Input bar + 새 노트 버튼
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    // 텍스트필드 + 제출 버튼
                    HStack(spacing: 6) {
                        Image(systemName: "timer")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        TextField("5:30  ·  1h 20m  ·  45s  ·  10", text: $inputText)
                            .accessibilityLabel(L("a11y.timer.input"))
                            .textFieldStyle(.plain)
                            .font(.system(size: 13))
                            .focused($focused)
                            .onSubmit { submit() }

                        // 유효한 입력이 있을 때만 제출 버튼 등장
                        if hasValidInput {
                            Button(action: submit) {
                                Image(systemName: "arrow.up.circle.fill")
                                    .font(.system(size: 22))
                                    .foregroundStyle(Color.accentColor)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(L("a11y.timer.start"))
                            .accessibilityInputLabels([L("a11y.input.start"), L("a11y.timer.start")])
                            .transition(.scale(scale: 0.6).combined(with: .opacity))
                        } else {
                            // 입력 형식 안내 — "25/5" 뽀모도로처럼 눈에 보이지 않는 문법이 있다.
                            Button(action: { showInputHelp.toggle() }) {
                                Image(systemName: "questionmark.circle")
                                    .font(.system(size: 13))
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help(L("timer.inputHelp.tooltip"))
                            .accessibilityLabel(L("timer.inputHelp.tooltip"))
                            .popover(isPresented: $showInputHelp, arrowEdge: .bottom) {
                                TimerInputHelpView { example in
                                    inputText = example
                                    showInputHelp = false
                                    focused = true
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.06)))
                    .leeoShake(trigger: rejectedInputs)

                    Button(action: addNewStickyNote) {
                        Image(systemName: "note.text.badge.plus")
                            .font(.system(size: 15, weight: .medium))
                            // 노란 종이 위의 노란 글리프는 대비가 1.3:1 이라 보이지 않았다 — 같은 계열의 짙은 호박색.
                            .foregroundStyle(Color(red: 0.70, green: 0.50, blue: 0.0))
                            .frame(width: 36, height: 36)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color(red: 1.0, green: 0.95, blue: 0.70)))
                    }
                    .buttonStyle(.plain)
                    .help("New Sticky Note")
                    .accessibilityLabel(L("New Sticky Note"))
                    .accessibilityInputLabels([L("intent.note.short"), L("New Sticky Note")])
                    // 윈도우로 열기 버튼은 각 타이머 행으로 이동 (해당 타이머만 윈도우로 열림)
                }

                if let preview = previewText {
                    Text(preview)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .padding(.leading, 12)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                // 타이머를 몇 번 만들어 본 사람에게 "25/5" 문법을 알려준다 (FeatureTips.swift).
                TipView(pomodoroTip, arrowEdge: .top) { action in
                    guard action.id == PomodoroInputTip.tryActionID else { return }
                    inputText = "25/5"
                    focused = true
                }
                .padding(.top, 4)
            }
            .animation(.spring(response: 0.25, dampingFraction: 0.8), value: hasValidInput)
            .animation(.easeInOut(duration: 0.15), value: previewText)
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 8)

            // Quick Start 프리셋 — **타이머가 하나도 없을 때만** 보인다.
            // 타이머가 생긴 뒤에는 새 타이머는 아래 "Add Timer" 행이,
            // 끝난 타이머를 다른 시간으로 다시 쓰는 건 각 행 안의 프리셋이 맡는다.
            VStack(spacing: 0) {
                if manager.entries.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 4) {
                            Image(systemName: "hand.tap")
                                .font(.system(size: 10, weight: .medium))
                                .accessibilityHidden(true)
                            Text("Quick Start")
                                .accessibilityAddTraits(.isHeader)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Color.accentColor.opacity(0.8))
                            Spacer()
                            PresetEditButton()
                        }
                        .foregroundStyle(Color.accentColor.opacity(0.8))
                        .padding(.leading, 2)

                        HStack(spacing: 8) {
                            ForEach(presetStore.usable) { preset in
                                Button(action: {
                                    let entry = TimerEntry(name: preset.label, targetSeconds: preset.seconds)
                                    entry.setRunning(true)
                                    manager.add(entry)
                                    PomodoroInputTip.record(isPomodoro: false)
                                }) {
                                    Text(preset.label).modifier(PresetButtonStyle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .animation(.spring(response: 0.3, dampingFraction: 0.8), value: manager.entries.isEmpty)

            // Timer list
            if manager.entries.isEmpty {
                Spacer()
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(manager.entries) { entry in
                            TimerRowView(entry: entry) {
                                manager.remove(entry)
                            }
                        }

                        // 타이머 추가 행
                        AddTimerRow { secs, label in
                            let entry = TimerEntry(name: label, targetSeconds: secs)
                            entry.setRunning(true)
                            manager.add(entry)
                            PomodoroInputTip.record(isPomodoro: false)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                }
            }

            // 발표를 마친 뒤(도는 타이머가 없을 때)에만 드물게 응원을 부탁한다 — 화면을 공유 중일 수 있다.
            // 응원 부탁은 이미 Pro 를 가진 사람에게만.
            if !showReviewGate, purchases.tier == .pro, !manager.entries.contains(where: { $0.isRunning }) {
                LeeoTipAskSlot<StickyPresenterSpec>(tipJar: StickyPresenterSpec.tipJar,
                                                    reached: StickyTipMoments.reachedNow)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
            }

            // 누른 자리로 타이머 창을 보내는 작은 화면 그림
            if !manager.entries.isEmpty {
                TimerPositionPad(manager: manager)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
            }

            // 배경음악 바 — 분위기 선택 · 재생 · 볼륨
            MusicBar()
        }
        .frame(minWidth: 280, minHeight: 180)
        .background(.regularMaterial)
        .background(ignoresSafeAreaEdges: .all)
        .onChange(of: manager.finishedTimersClosed) { askForReviewAfterTalk() }
        // 넘겨받은 시간은 입력 칸에 채우기만 한다 — 시작은 사람이 누른다.
        .onReceive(manager.$handoffInput) { text in
            guard let text else { return }
            inputText = text
            focused = true
            manager.handoffInput = nil
        }
        .leeoReviewGate(StickyPresenterSpec.self, isPresented: $showReviewGate)
    }

    /// 끝난 타이머를 지운 때 — 발표를 마치고 정리하는 순간에 "즐겁게 쓰고 계신가요?"를 묻는다.
    /// 화면을 공유 중일 수 있으니 아직 도는 타이머가 하나라도 있으면 묻지 않는다.
    private func askForReviewAfterTalk() {
        // 무료로 다섯 번째 발표를 마쳤으면 그때 한 번만 Plus 를 보인다 (만족도 질문은 다음으로).
        if !manager.entries.contains(where: { $0.isRunning }), purchases.takeTalksMoment() {
            Paywall.present(.talks)
            return
        }
        guard LeeoReviewRequest.shouldRequest() else { return }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard !showReviewGate, !manager.entries.contains(where: { $0.isRunning }),
                  LeeoReviewRequest.shouldRequest() else { return }
            LeeoReviewRequest.markRequested()
            showReviewGate = true
        }
    }

    private func submit() {
        let raw = inputText.trimmingCharacters(in: .whitespaces)
        guard !raw.isEmpty else { return }

        // 슬래시 입력("25/5")은 뽀모도로로 만든다.
        if let config = parsePomodoroInput(raw) {
            addPomodoro(config)
            inputText = ""
            focused = true
            return
        }

        let secs = parseTimerInput(raw)
        guard secs > 0 else {
            rejectedInputs += 1
            return
        }
        let entry = TimerEntry(name: raw, targetSeconds: secs)
        entry.setRunning(true)
        manager.add(entry)
        PomodoroInputTip.record(isPomodoro: false)
        inputText = ""
        focused = true
    }

    /// 집중 구간부터 시작하는 뽀모도로 타이머를 추가한다.
    private func addPomodoro(_ config: PomodoroConfig) {
        let entry = TimerEntry(
            name: config.label,
            targetSeconds: config.seconds(for: .focus),
            pomodoro: config
        )
        entry.setRunning(true)
        manager.add(entry)
        PomodoroInputTip.record(isPomodoro: true)
    }

    private func addNewStickyNote() {
        NoteManager.shared.addNoteAtRandomPosition()
    }
}

// MARK: - Timer Input Help
/// 입력창이 알아듣는 형식 목록. 예시를 누르면 입력창에 채워 준다 — 읽고 따라 치는 것보다
/// 한 번 눌러 미리보기 문구가 어떻게 바뀌는지 보는 편이 빨리 익는다.
struct TimerInputHelpView: View {
    let onPick: (String) -> Void

    private let examples: [(String, String)] = [
        ("10", "timer.inputHelp.minutes"),
        ("5:30", "timer.inputHelp.colon"),
        ("1:15:00", "timer.inputHelp.hms"),
        ("1h 20m", "timer.inputHelp.units"),
        ("45s", "timer.inputHelp.seconds"),
        ("25/5", "timer.inputHelp.pomodoro"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L("timer.inputHelp.title"))
                .font(.system(size: 12, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            ForEach(examples.indices, id: \.self) { i in
                let (example, key) = examples[i]
                Button(action: { onPick(example) }) {
                    HStack(spacing: 10) {
                        Text(example)
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .frame(width: 64, alignment: .leading)
                        Text(L(key))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Divider()
            Text(L("timer.inputHelp.footer"))
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(width: 280)
    }
}

// MARK: - Timer Row View (list item)
struct TimerRowView: View {
    @ObservedObject var entry: TimerEntry
    let onRemove: () -> Void
    @Environment(\.colorSchemeContrast) private var contrast

    @ObservedObject private var presetStore = TimerPresetStore.shared

    private var timeColor: Color {
        if entry.isFinished { return Color(red: 1, green: 0.22, blue: 0.37) }
        // 뽀모도로는 남은 시간 색으로 지금이 집중인지 휴식인지 알려준다.
        if entry.isPomodoro { return entry.phase.color }
        return .primary
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 1) {
                    if entry.isPomodoro {
                        pomodoroLabel
                    } else {
                        Text(entry.name)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Text(formatTime(entry.remaining))
                        .font(.system(size: 30, weight: .bold, design: .monospaced))
                        .foregroundStyle(timeColor)
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                        .animation(.linear(duration: 0.3), value: entry.remaining)
                        // 끝난 상태는 빨간색만으로 알리지 않고 말로도 알린다.
                        .accessibilityLabel(entry.isFinished
                            ? L("a11y.timer.finished")
                            : L("a11y.timer.remaining", formatTime(entry.remaining)))
                }
                .accessibilityElement(children: .combine)

                if showsNextChoices {
                    Spacer(minLength: 0)
                    dismissChoicesButton
                } else {
                    controlButtons
                }
            }

            // 끝나면 다음에 할 일만 남긴다 — 버튼 3줄을 감추고 다음 타이머 선택지만 보인다.
            // 지금 고르고 싶은 게 아니면 X 로 접어 원래 버튼으로 돌아간다.
            if showsNextChoices {
                nextChoicesRow
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: showsNextChoices)
        // 다시 돌기 시작하면 접어 둔 것을 잊는다 — 다음에 끝날 때 또 선택지를 보여 준다.
        .onChange(of: entry.isFinished) { _, finished in
            if !finished { choicesDismissed = false }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(rowBackground)
        .contentShape(Rectangle())   // 셀 전체(빈 공간 포함)에서 hover 감지
        // 행 hover 시 해당 위젯에 점선 테두리(위치 표시). 감추기 상태면 hover 동안 잠깐 띄움.
        .onHover { hovering in
            entry.isLocating = hovering
            if entry.isWidgetHidden {
                if hovering { entry.widgetPanel?.orderFront(nil) }
                else { entry.widgetPanel?.orderOut(nil) }
            }
        }
    }

    /// 끝난 뒤 선택지를 X 로 접었는지.
    @State private var choicesDismissed = false
    /// 참가자 휴대폰에 남은 시간 띄우기 — QR (→ ParticipantQRView).
    @State private var showsParticipantQR = false

    private var showsNextChoices: Bool { entry.isFinished && !choicesDismissed }

    private var controlButtons: some View {
            VStack(spacing: 6) {
                // 1행 — 시간 조절: 일시정지를 가운데 두고 좌우에 -30s / +30s
                HStack(spacing: 6) {
                    Button(action: { entry.subtractSeconds() }) {
                        Text("−30s").modifier(CtrlButtonStyle(fg: .secondary, bg: Color.primary.opacity(0.06)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("a11y.timer.minus30"))
                    .accessibilityInputLabels([L("a11y.input.minus30"), L("a11y.timer.minus30")])

                    Button(action: {
                        if entry.isFinished { entry.reset() }
                        entry.toggleRunning()
                    }) {
                        Image(systemName: entry.isRunning ? "pause.fill" : "play.fill")
                            .modifier(CtrlButtonStyle(fg: .primary, bg: Color.primary.opacity(0.06)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(entry.isRunning ? L("teleprompter.pause") : L("teleprompter.play"))

                    Button(action: { entry.addSeconds() }) {
                        Text("+30s").modifier(CtrlButtonStyle(fg: .secondary, bg: Color.primary.opacity(0.06)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("a11y.timer.plus30"))
                    .accessibilityInputLabels([L("a11y.input.plus30"), L("a11y.timer.plus30")])
                }

                // 2행 — 위젯 제어: 감추기/표시 · 불러오기 · 윈도우
                HStack(spacing: 6) {
                    // 위젯 표시/감추기 토글 (눈동자 통합)
                    Button(action: toggleWidgetVisibility) {
                        Text(entry.isWidgetHidden ? L("Show") : L("Hide"))
                            .modifier(CtrlButtonStyle(
                                fg: entry.isWidgetHidden ? .secondary : Color.accentColor,
                                bg: entry.isWidgetHidden ? Color.primary.opacity(0.06) : Color.accentColor.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                    .help("Show / hide widget")

                    // 불러오기: 위젯을 패널 옆으로 정렬해 앞으로 (화면 밖으로 사라졌을 때 되찾기)
                    Button(action: { NoteManager.shared.snapWidgetToPanel(for: entry) }) {
                        Text("Align").modifier(CtrlButtonStyle(fg: .secondary, bg: Color.primary.opacity(0.06)))
                    }
                    .buttonStyle(.plain)
                    .help("Align widget next to the panel")

                    // 윈도우: 이 타이머를 별도 윈도우로 열기 (화면 공유 / AirPlay)
                    Button(action: {
                        guard Gate.open(.timerWindow) else { return }
                        NoteManager.shared.openTimerWindow(for: entry)
                    }) {
                        Text("Window").modifier(CtrlButtonStyle(fg: .secondary, bg: Color.primary.opacity(0.06)))
                    }
                    .buttonStyle(.plain)
                    .help("Open in a window (screen share / AirPlay)")
                }

                // 3행 — 테마 · (빈칸) · 삭제
                HStack(spacing: 6) {
                    // 테마 전환 (시스템 → 라이트 → 다크 순환)
                    Button(action: advanceTheme) {
                        Image(systemName: entry.theme.icon)
                            .modifier(CtrlButtonStyle(fg: .secondary, bg: Color.primary.opacity(0.06)))
                    }
                    .buttonStyle(.plain)
                    .help(L("timer.theme", entry.theme.localizedName))
                    .accessibilityLabel(L("timer.theme", entry.theme.localizedName))
                    .accessibilityInputLabels([L("a11y.input.theme"), L("timer.theme", entry.theme.localizedName)])

                    // 참가자 휴대폰에 남은 시간 — QR 을 찍으면 앱 없이 크게 뜬다. 무료.
                    Button(action: { showsParticipantQR = true }) {
                        Image(systemName: "qrcode")
                            .modifier(CtrlButtonStyle(fg: .secondary, bg: Color.primary.opacity(0.06)))
                    }
                    .buttonStyle(.plain)
                    .help(L("timer.share.title"))
                    .accessibilityLabel(L("timer.share.title"))
                    .popover(isPresented: $showsParticipantQR, arrowEdge: .bottom) {
                        ParticipantQRView(entry: entry)
                    }

                    // 프리셋 크기 S / M / L
                    HStack(spacing: 3) {
                        ForEach(WidgetSize.allCases, id: \.self) { size in
                            let isCurrent = entry.widgetSize == size
                            Button(action: { NoteManager.shared.setWidgetSize(size, for: entry) }) {
                                Text(size.rawValue)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(isCurrent ? Color.accentColor : .secondary)
                                    .frame(width: 26, height: 30)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(isCurrent ? Color.accentColor.opacity(0.12)
                                                            : Color.primary.opacity(0.06))
                                    )
                                    // 지금 크기를 색만이 아니라 테두리로도 표시한다.
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .strokeBorder(isCurrent ? Color.accentColor.opacity(0.6) : .clear, lineWidth: 1.5)
                                    )
                            }
                            .buttonStyle(.plain)
                            .help(L("timer.widgetSize", size.rawValue, Int(size.side)))
                            .accessibilityLabel(L("timer.widgetSize", size.rawValue, Int(size.side)))
                            .accessibilityAddTraits(isCurrent ? .isSelected : [])
                            .accessibilityInputLabels([size.rawValue, L("a11y.input.size", size.rawValue)])
                        }
                    }

                    Button(action: onRemove) {
                        Image(systemName: "xmark")
                            .modifier(CtrlButtonStyle(fg: .white, bg: Color(red: 1, green: 0.27, blue: 0.23)))
                    }
                    .buttonStyle(.plain)
                    .help("Delete timer")
                    .accessibilityLabel(L("Delete timer"))
                    .accessibilityInputLabels([L("a11y.input.delete"), L("Delete timer")])
                }
            }
    }

    // 끝난 타이머를 이 자리에서 다시 시작하는 선택지.
    // 누르면 새 타이머를 만들지 않고 **이 타이머**를 곧바로 다시 돌린다 —
    // 창 위치·크기·테마가 그대로 유지된다. 맨 앞은 방금과 같은 시간이다.
    private var nextChoicesRow: some View {
        let again = shortTimeLabel(entry.targetSeconds)
        return VStack(alignment: .leading, spacing: 6) {
            Text(L("timer.next.title"))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color.accentColor.opacity(0.8))
                .accessibilityAddTraits(.isHeader)

            HStack(spacing: 6) {
                Button(action: {
                    entry.reset()
                    entry.setRunning(true)
                }) {
                    Label(again, systemImage: "arrow.counterclockwise").modifier(PresetButtonStyle())
                }
                .buttonStyle(.plain)
                .help(L("timer.again", again))
                .accessibilityLabel(L("timer.again", again))

                // 방금과 같은 시간은 맨 앞 버튼이 맡으므로 프리셋에서는 뺀다.
                ForEach(presetStore.usable.filter { $0.seconds != entry.targetSeconds }) { preset in
                    Button(action: { entry.restart(seconds: preset.seconds, name: preset.label) }) {
                        Text(preset.label).modifier(PresetButtonStyle())
                    }
                    .buttonStyle(.plain)
                    .help(L("timer.restartAs", preset.label))
                    .accessibilityLabel(L("timer.restartAs", preset.label))
                    .accessibilityInputLabels([preset.label, L("timer.restartAs", preset.label)])
                }
            }
        }
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    private var dismissChoicesButton: some View {
        Button(action: { choicesDismissed = true }) {
            Image(systemName: "xmark")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.secondary)
                .frame(width: 26, height: 26)
                .background(Circle().fill(Color.primary.opacity(0.06)))
        }
        .buttonStyle(.plain)
        .help(L("timer.next.dismiss"))
        .accessibilityLabel(L("timer.next.dismiss"))
        .transition(.opacity)
    }

    // 뽀모도로 행 머리말 — 구간 배지 + 설정값 + 몇 번째 사이클인지
    private var pomodoroLabel: some View {
        HStack(spacing: 5) {
            HStack(spacing: 3) {
                Image(systemName: entry.phase.icon)
                    .font(.system(size: 9, weight: .bold))
                Text(entry.phase.title)
                    .font(.system(size: 10, weight: .bold))
            }
            .foregroundStyle(contrast == .increased ? Color.primary : entry.phase.color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(entry.phase.color.opacity(0.14)))

            Text("\(entry.name) · #\(entry.cycleNumber)")
                .font(.system(size: 10, weight: .medium))
                .leeoRolling(entry.cycleNumber)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .animation(.easeInOut(duration: 0.2), value: entry.phase)
    }

    // 표시/감추기 토글: Show는 숨긴 그 자리에서 그대로 다시 보이게 함 (위치 이동 없음).
    // 위치 정렬은 Align 버튼 전용.
    /// 다음 테마로. 카멜레온 차례인데 화면 기록 권한이 없으면 먼저 이유를 설명하고,
    /// 사용자가 건너뛰면 카멜레온을 지나 다음 테마로 간다.
    private func advanceTheme() {
        // 무료면 카멜레온을 건너뛴다. 처음 건너뛸 때 한 번 Plus 를 보인다.
        if entry.theme.cycled == .chameleon, !Gate.isOpen(.chameleon) {
            Paywall.offer(.feature(.chameleon))
        }
        var next = entry.theme.next
        if next == .chameleon, !ScreenCapturePrimer.confirmChameleon() {
            next = next.next
        }
        entry.theme = next
    }

    private func toggleWidgetVisibility() {
        if entry.isWidgetHidden {
            entry.widgetPanel?.orderFront(nil)
            entry.isWidgetHidden = false
        } else {
            entry.widgetPanel?.orderOut(nil)
            entry.isWidgetHidden = true
        }
    }

    @ViewBuilder
    private var rowBackground: some View {
        if #available(macOS 26.0, *) {
            RoundedRectangle(cornerRadius: 14)
                .fill(.clear)
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 14))
        } else {
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.primary.opacity(0.05))
        }
    }

    private func formatTime(_ t: TimeInterval) -> String {
        let h = Int(t) / 3600
        let m = (Int(t) % 3600) / 60
        let s = Int(t) % 60
        return h > 0
            ? String(format: "%d:%02d:%02d", h, m, s)
            : String(format: "%02d:%02d", m, s)
    }
}

// MARK: - Rounded Rect Progress Shape
// 진행 표시를 원이 아니라 **창 자신의 둥근 사각형 윤곽**으로 그린다.
//
// 사각형을 쓰는 진짜 이유는 모양이 달라서가 아니라 **네 꼭짓점이 눈금 역할**을 하기 때문이다.
// 원에는 기준점이 없어서 "지금 몇 % 지났나"를 각도로 눈대중해야 한다.
// 좌상단 꼭짓점에서 출발해 시계방향으로 돌면 꼭짓점이 정확히 0 / 25 / 50 / 75% 에 떨어진다.
// (둘레 = 4 × (직선 + 호) 이고 꼭짓점 사이 간격이 정확히 그 1/4이다)
//
//        0%
//        ┌────────┐ 25%
//        │        │
//        │        │
//   75%  └────────┘ 50%
//
// "오른쪽 변을 타고 있으면 1/4 ~ 1/2 사이" 처럼 숫자를 읽지 않고도 구간이 파악된다.
// 발표 중 흘긋 보는 용도에서는 이게 남은 시간 숫자보다 빠르다.
//
// 덤으로 정사각형 창에서 원이 버리던 네 모서리 공간이 살아나 숫자를 크게 쓸 수 있다.
struct RoundedRectProgress: Shape {
    var cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        // 반지름이 변 길이의 절반을 넘으면 모서리가 겹쳐 경로가 뒤집힌다.
        let r = min(cornerRadius, min(rect.width, rect.height) / 2)

        let topLeft     = CGPoint(x: rect.minX + r, y: rect.minY + r)
        let topRight    = CGPoint(x: rect.maxX - r, y: rect.minY + r)
        let bottomRight = CGPoint(x: rect.maxX - r, y: rect.maxY - r)
        let bottomLeft  = CGPoint(x: rect.minX + r, y: rect.maxY - r)

        // y축이 아래로 향하는 좌표계라 각도가 커질수록 화면상 시계방향으로 돈다.
        // 좌상단 꼭짓점의 "대각선 지점"인 225°에서 출발해야 꼭짓점이 1/4 눈금에 맞는다.
        func point(_ center: CGPoint, _ degrees: CGFloat) -> CGPoint {
            let a = degrees * .pi / 180
            return CGPoint(x: center.x + r * cos(a), y: center.y + r * sin(a))
        }

        var p = Path()
        p.move(to: point(topLeft, 225))
        p.addArc(center: topLeft, radius: r,
                 startAngle: .degrees(225), endAngle: .degrees(270), clockwise: false)
        p.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        p.addArc(center: topRight, radius: r,
                 startAngle: .degrees(270), endAngle: .degrees(360), clockwise: false)   // 25%가 이 호의 한가운데
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        p.addArc(center: bottomRight, radius: r,
                 startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)      // 50%
        p.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        p.addArc(center: bottomLeft, radius: r,
                 startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)    // 75%
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addArc(center: topLeft, radius: r,
                 startAngle: .degrees(180), endAngle: .degrees(225), clockwise: false)   // 출발점으로 복귀
        return p
    }
}

// MARK: - Corner Grip Shape (우하단 모서리: 둥글게 휘는 코너 브래킷)
// 직각 대신 위젯의 둥근 모서리를 따라 흐르는 곡선으로 그려 "잡아당기는" 느낌을 준다.
struct CornerGrip: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let r = min(rect.width, rect.height) * 0.85   // 곡률 — 클수록 더 둥글게
        // 오른쪽 변 ↓ → 둥근 코너 → 아래쪽 변 ←
        p.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        p.addQuadCurve(
            to: CGPoint(x: rect.maxX - r, y: rect.maxY),
            control: CGPoint(x: rect.maxX, y: rect.maxY)   // 모서리 꼭짓점이 제어점
        )
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        return p
    }
}

// MARK: - Native Resize Handle
// 투명 NSView. mouseDown 시 OS 이벤트 추적 루프(trackEvents)를 돌려
// 네이티브 가장자리 리사이즈와 동일한 이벤트 레이트로 윈도우를 조절한다.
// 창은 항상 정사각형으로 유지되며, 크기는 마우스의 세로 이동량에만 비례한다.
struct NativeResizeHandle: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { ResizeHandleNSView() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

final class ResizeHandleNSView: NSView {
    // 이 값이 true(투명 뷰의 기본값)면 isMovableByWindowBackground 창에서 AppKit이
    // 그립 위 클릭까지 "창 끌기"로 가져가, 리사이즈 대신(또는 리사이즈와 동시에) 창이 이동한다.
    // 리사이즈 핸들에서는 반드시 꺼야 한다.
    override var mouseDownCanMoveWindow: Bool { false }

    /// 마우스 수직 이동량 대비 창이 자라는 비율. 1.0 이면 마우스와 1:1.
    /// **아래로 100 끌면 100 자란다 (화면상 커서와 같은 픽셀만큼).**
    ///
    /// 1:1은 실측상 정확했지만("마우스Δy=75.3 → 크기 200→276") 손으로 써보니 너무 빨랐다.
    /// 창이 200pt로 작아서 같은 75pt라도 원래 크기의 +38%가 되고, Retina에서는
    /// 픽셀 152개가 늘어나 체감이 훨씬 크기 때문이다.
    /// 참고로 macOS 네이티브 비율고정 창(정사영 방식)은 정사각형·수직 드래그에서 정확히 0.5다.
    ///
    /// 손으로 맞춘 값이다: 1.0 → 0.5 → 0.25 → 0.4 → 0.45 → 0.6 → 다시 1.0.
    /// 1.0 이 자연스러운 기준점인 이유: 마우스 좌표는 pt 단위인데 Retina 화면은 1pt = 2px 라,
    /// 0.6 이면 커서가 화면에서 100px 움직일 때 창은 60px 만 자라 "손보다 덜 따라온다"고 느껴진다.
    /// 1.0 이면 화면상 커서 이동 픽셀 수와 창이 자라는 픽셀 수가 일치한다.
    /// 더 필요하면 1.0 을 넘겨도 된다 (1.5 → 100 끌면 150).
    /// 조절이 필요하면 이 상수만 바꾸면 된다 (0.3 → 100 끌면 30, 0.5 → 100 끌면 50).
    private static let resizeGain: CGFloat = 1.0

    override func resetCursorRects() {
        // 대각 리사이즈에 대응하는 공개 커서가 없어 crosshair로 표시
        addCursorRect(bounds, cursor: .crosshair)
    }

    override func mouseDown(with event: NSEvent) {
        guard let window = self.window else { return }

        // 비율은 반드시 **콘텐츠** 기준으로 잡는다.
        // 제목표시줄이 있는 창(Window 버튼으로 여는 창)에서 창 프레임 기준으로 계산하면
        // 프레임 비율(콘텐츠+타이틀바)을 유지하려다 콘텐츠가 정사각형에서 어긋나고,
        // 그 어긋난 만큼 창이 끈 것보다 커진다. 테두리 없는 위젯은 콘텐츠 = 프레임이라 동일하게 동작.
        let startContent = window.contentRect(forFrameRect: window.frame)
        let chromeHeight = window.frame.height - startContent.height   // 제목표시줄 높이 (위젯은 0)
        let startMouse = NSEvent.mouseLocation          // 화면 좌표(좌하단 원점)
        // 타이머 위젯은 **항상 정사각형**이 요구사항이므로 현재 크기에서 비율을 유도하지 않는다.
        // 유도하면 창이 한 번이라도 정사각형에서 벗어났을 때 그 비율이 그대로 굳어버린다.
        // 1로 고정하면 어긋난 창도 첫 리사이즈에서 정사각형으로 되돌아온다(self-healing).
        let aspect: CGFloat = 1
        // 최소 크기도 콘텐츠 기준으로 환산 — 프레임 기준 값을 그대로 쓰면 타이틀바만큼 과하게 잘린다.
        let minSize = NSSize(
            width:  max(80, window.minSize.width),
            height: max(80, window.minSize.height - chromeHeight)
        )

        let content = window.contentView
        content?.viewWillStartLiveResize()

        // OS 이벤트 큐를 직접 소비하는 중첩 추적 루프 — DragGesture보다 촘촘함
        window.trackEvents(
            matching: [.leftMouseDragged, .leftMouseUp],
            timeout: NSEvent.foreverDuration,
            mode: .eventTracking
        ) { tracked, stop in
            guard let tracked else { stop.pointee = true; return }

            switch tracked.type {
            case .leftMouseUp:
                stop.pointee = true

            case .leftMouseDragged:
                let mouse = NSEvent.mouseLocation
                let dH = startMouse.y - mouse.y          // 아래로 끌면 +

                // 크기는 **마우스의 수직 이동량만** 으로 결정하고, 너비는 비율(정사각형)대로 따라간다.
                // 자라는 양은 resizeGain 배 — 아래로 100 끌면 100 자란다. 세로 이동량에만 비례하므로
                // 배율이 얼마든 "끈 만큼에 비례해서" 커지는 예측 가능한 움직임은 유지된다.
                //
                // 가로 이동량은 의도적으로 무시한다. 비율이 고정된 이상 모서리가 포인터를 항상
                // 따라가는 것은 기하학적으로 불가능하고(가능한 위치는 Δ가로 = aspect × Δ세로
                // 직선 위뿐), 정사영처럼 두 축을 섞으면 세로로만 끌었을 때 절반만 자라 답답해진다.
                // 세로 하나만 기준으로 삼으면 "끈 만큼 높이가 커지고 너비는 비율만큼"이라
                // 움직임이 그대로 예측된다. 가로 드래그가 크기를 바꾸지 않는 것은 의도된 동작.
                var newH = startContent.height + dH * Self.resizeGain
                var newW = newH * aspect
                // 최소 크기 클램프 (비율 유지)
                if newW < minSize.width  { newW = minSize.width;  newH = newW / aspect }
                if newH < minSize.height { newH = minSize.height; newW = newH * aspect }

                // 콘텐츠 사각형을 만들어 프레임으로 환산 — **좌상단 모서리 고정**.
                // 우하단을 끌면 좌상단이 제자리에 있는 것이 표준 리사이즈 동작이므로 이쪽으로 확정.
                // 창은 오른쪽·아래로 자란다.
                //
                // 알려진 특성(버그 아님): 좌상단 고정 + 정사각형이면 우하단 그립은 항상 45°
                // 대각선으로 움직인다. 마우스를 45°보다 가파르게 끌면 그립이 마우스보다 멀리 간다
                // (아래로만 100 끌면 그립은 141 이동). 우상단 고정으로 바꾸면 사라지지만
                // 그때는 창이 왼쪽으로 퍼져 표준 동작에서 벗어나므로 채택하지 않았다.
                let newContent = NSRect(
                    x: startContent.origin.x,
                    y: startContent.maxY - newH,
                    width: newW,
                    height: newH
                )
                window.setFrame(window.frameRect(forContentRect: newContent), display: true)

            default:
                break
            }
        }

        content?.viewDidEndLiveResize()
    }
}

// MARK: - Window Drag
/// 타이머 창을 아무 곳이나 잡고 끌어 옮기게 한다.
///
/// 예전에는 창의 `isMovableByWindowBackground` 에만 맡겼다. 그 방식은 NSHostingView 가
/// 클릭 지점에서 `mouseDownCanMoveWindow == true` 를 돌려줘야 동작하는데, 이 값은
/// SwiftUI 내부 구현에 달려 있어 macOS 27 에서 창이 더 이상 끌리지 않게 됐다.
/// 그래서 macOS 15 부터는 SwiftUI 제스처로 받아 창 위치를 직접 옮긴다.
/// 14 에서는 예전 방식이 그대로 동작하므로 창 설정(`isMovableByWindowBackground`)에 맡긴다.
///
/// 위치는 **화면 좌표**(`NSEvent.mouseLocation`)로 계산한다. 제스처의 translation 은
/// 뷰 좌표라 창이 움직이면 기준도 같이 움직여 떨린다. 리사이즈 그립과 같은 방식이다.
///
/// 이 제스처는 SwiftUI 콘텐츠에만 걸린다. 리사이즈 그립(ResizeHandleNSView)은 NSView 라
/// 클릭을 직접 받고, 닫기 버튼은 자식 제스처라 이 제스처보다 먼저 이긴다.
///
/// 시도했다가 버린 방법 (macOS 26 에서 합성 마우스 이벤트로 확인):
/// - `performDrag(with:)`, `WindowDragGesture`: 끌기를 창 서버에 넘기는 방식이라, 마우스가
///   끌기 시작 전에 떨어지면 끌기가 끝나지 않고 놓은 뒤에도 창이 커서를 따라다녔다.
///   `WindowDragGesture` 는 시작 문턱만큼 창이 커서보다 뒤처지기도 한다.
/// - 창 전체를 덮는 투명 NSView 에서 직접 처리: 그 NSView 까지 클릭이 내려오게 하려고
///   링·배경을 `.allowsHitTesting(false)` 로 두면 그립 위 클릭이 창에 아예 오지 않아 리사이즈가 죽었다.
struct WindowDraggable: ViewModifier {
    /// 타이머 창의 `isMovableByWindowBackground` 값. 제스처를 쓰는 15 이상에서는 꺼야 한다 —
    /// 둘 다 켜 두면 AppKit 과 제스처가 같은 끌기를 동시에 잡는다.
    static var usesWindowBackground: Bool {
        if #available(macOS 15.0, *) { return false }
        return true
    }

    /// 끌기를 시작한 순간의 창과, 그때의 창 원점·마우스 위치 (둘 다 화면 좌표)
    private struct DragStart {
        weak var window: NSWindow?
        let origin: NSPoint
        let mouse: NSPoint
    }
    @State private var dragStart: DragStart?

    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            content
                .gesture(drag)
                // 이 앱은 `.accessory` 라 거의 늘 비활성 상태다. 이게 없으면 첫 클릭이
                // 창 활성화에만 쓰여 "한 번 눌렀다 다시 끌어야" 움직인다.
                .allowsWindowActivationEvents()
        } else {
            content
        }
    }

    private var drag: some Gesture {
        // 문턱 0 — 누른 지점이 커서에 그대로 붙어 따라온다.
        DragGesture(minimumDistance: 0)
            .onChanged { _ in
                // 시작점은 **마우스를 누른 순간에만** 새로 잡는다 (첫 onChanged 는 mouseDown 처리 중에 불린다).
                // onEnded 에만 기대면 안 된다: 리사이즈 그립을 누르면 이 제스처도 같이 시작되는데,
                // 그립의 추적 루프가 mouseUp 을 먹어 onEnded 가 오지 않는다. 그러면 옛 시작점이 남아
                // 다음 끌기에서 창이 엉뚱한 곳으로 튄다.
                // 창도 이 이벤트에서 얻는다 — WindowReader 는 비동기로 채워져 첫 끌기 때 비어 있을 수 있다.
                if let event = NSApp.currentEvent, event.type == .leftMouseDown {
                    if let window = event.window, !Self.pressedOnResizeHandle(event, in: window) {
                        dragStart = DragStart(window: window, origin: window.frame.origin,
                                              mouse: NSEvent.mouseLocation)
                    } else {
                        dragStart = nil
                    }
                }
                guard let start = dragStart, let window = start.window else { return }
                let mouse = NSEvent.mouseLocation
                window.setFrameOrigin(NSPoint(x: start.origin.x + mouse.x - start.mouse.x,
                                              y: start.origin.y + mouse.y - start.mouse.y))
            }
            .onEnded { _ in dragStart = nil }
    }

    /// 리사이즈 그립 위에서 누른 것이면 그립 몫이다 — 창을 옮기지 않는다.
    private static func pressedOnResizeHandle(_ event: NSEvent, in window: NSWindow) -> Bool {
        guard let content = window.contentView, let frame = content.superview else { return false }
        return content.hitTest(frame.convert(event.locationInWindow, from: nil)) is ResizeHandleNSView
    }
}

// MARK: - Window Close Button
/// 타이머 위젯·"윈도우" 창의 닫기 버튼. "윈도우" 창의 신호등은 발표 화면에서 튀어 숨겼고(NoteManager)
/// 위젯은 테두리 없는 창이라 원래 없으므로,
/// 그 자리에 **macOS 닫기 버튼과 같은 모양**(14pt 빨간 원, 버튼에 올렸을 때만 ×)을 대신 둔다.
/// 다른 Mac 창을 닫던 손버릇 그대로 왼쪽 위에서 닫을 수 있게 하려는 것.
///
/// 링 위에 올라가므로 배경색 테두리(halo)를 둘러 링에서 떼어 보이게 한다.
/// 누르는 영역은 그림보다 넓게(26pt) 잡는다 — 이 밖은 창 이동(WindowDraggable) 영역이라
/// 빗나가면 창이 끌린다.
struct WindowCloseButton: View {
    var halo: Color
    let action: () -> Void
    @State private var isHovered = false

    /// macOS 창 닫기 버튼의 빨강 (#FF5F57)
    private static let red = Color(red: 1, green: 0.373, blue: 0.341)

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(Self.red)
                Circle().strokeBorder(Color.black.opacity(0.15), lineWidth: 0.5)
                Image(systemName: "xmark")
                    .font(.system(size: 7, weight: .black))
                    .foregroundStyle(Color(red: 0.35, green: 0, blue: 0).opacity(0.8))
                    .opacity(isHovered ? 1 : 0)
            }
            .frame(width: 14, height: 14)
            .background(Circle().fill(halo).padding(-2.5))
            .frame(width: 26, height: 26)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressDimStyle())
        .onHover { isHovered = $0 }
        .accessibilityLabel(L("Close"))
    }

    /// 누르는 동안 살짝 어두워진다 — macOS 신호등 버튼과 같은 반응.
    private struct PressDimStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label.brightness(configuration.isPressed ? -0.15 : 0)
        }
    }
}

// MARK: - Quick Preset Editor
/// 프리셋 줄 옆 ✏︎ 버튼. 팝오버를 띄우는 일만 한다.
struct PresetEditButton: View {
    @State private var isEditing = false

    var body: some View {
        Button(action: { if Gate.open(.presets) { isEditing = true } }) {
            Image(systemName: "slider.horizontal.3")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Color.accentColor.opacity(0.8))
                .frame(width: 22, height: 20)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color.accentColor.opacity(0.10)))
        }
        .buttonStyle(.plain)
        .help("Edit quick presets")
        .accessibilityLabel(L("Edit quick presets"))
        .accessibilityInputLabels([L("a11y.input.presets"), L("Edit quick presets")])
        .popover(isPresented: $isEditing, arrowEdge: .bottom) {
            PresetEditorView()
        }
    }
}

/// 프리셋 목록 편집기. 값을 고치는 즉시 저장·반영된다 —
/// "확인" 버튼을 두면 팝오버를 그냥 닫았을 때 방금 친 값이 날아간다.
struct PresetEditorView: View {
    @ObservedObject private var store = TimerPresetStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "hand.tap")
                    .font(.system(size: 10, weight: .medium))
                    .accessibilityHidden(true)
                Text("Quick Presets")
                    .accessibilityAddTraits(.isHeader)
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Button(action: { store.restoreDefaults() }) {
                    Text("Reset")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help(L("preset.restore", TimerPresetStore.defaults.joined(separator: " / ")))
            }
            .foregroundStyle(Color.accentColor.opacity(0.8))

            Text("Same format as the input field —  5:30 · 1h 20m · 45s · 10")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 6) {
                ForEach(store.items) { item in
                    presetRow(item)
                }
            }

            Button(action: { withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) { store.add() } }) {
                HStack(spacing: 5) {
                    Image(systemName: "plus")
                        .font(.system(size: 9, weight: .bold))
                    Text("Add preset")
                        .font(.system(size: 11, weight: .medium))
                    Spacer()
                }
                .foregroundStyle(store.canAdd ? Color.accentColor : Color.secondary.opacity(0.5))
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(Color.accentColor.opacity(store.canAdd ? 0.08 : 0.03))
                )
            }
            .buttonStyle(.plain)
            .disabled(!store.canAdd)
            .help(store.canAdd ? L("Add a preset") : L("preset.max", TimerPresetStore.maxCount))

            if store.usable.isEmpty {
                Label("No readable preset — buttons stay hidden", systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(Color(red: 0.95, green: 0.6, blue: 0.1))
            }
        }
        .padding(14)
        .frame(width: 250)
    }

    @ViewBuilder
    private func presetRow(_ item: TimerPreset) -> some View {
        HStack(spacing: 8) {
            TextField("5m", text: binding(for: item))
                .textFieldStyle(.plain)
                .accessibilityLabel(L("a11y.preset.field"))
                .font(.system(size: 12, design: .monospaced))
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 7).fill(Color.primary.opacity(0.06)))

            // 어떻게 읽혔는지 그 자리에서 보여준다 — 오타를 저장 후에 발견하지 않도록.
            Text(item.isValid ? item.label : "—")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(item.isValid ? Color.accentColor : Color.secondary.opacity(0.5))
                .frame(minWidth: 44, alignment: .leading)
                .lineLimit(1)

            Button(action: { withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) { store.remove(item.id) } }) {
                Image(systemName: "minus.circle.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(store.canRemove ? Color(red: 1, green: 0.27, blue: 0.23) : Color.secondary.opacity(0.3))
            }
            .buttonStyle(.plain)
            .disabled(!store.canRemove)
            .help(store.canRemove ? L("Remove preset") : L("Keep at least one preset"))
            .accessibilityLabel(L("Remove preset"))
        }
    }

    /// id 로 찾아 쓰는 바인딩. 인덱스로 묶으면 편집 중 한 칸을 지웠을 때
    /// 남은 TextField 들이 엉뚱한 칸을 가리킨다.
    private func binding(for item: TimerPreset) -> Binding<String> {
        Binding(
            get: { TimerPresetStore.shared.items.first { $0.id == item.id }?.raw ?? "" },
            set: { TimerPresetStore.shared.setRaw($0, for: item.id) }
        )
    }
}

// MARK: - 프리셋 버튼 공통 스타일 (Quick Start · Add Timer · 행 안의 다시 쓰기 모두 동일)
struct PresetButtonStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Color.accentColor)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.accentColor.opacity(0.12))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(Color.accentColor.opacity(0.3), lineWidth: 1)
                    )
            )
    }
}

// MARK: - 컨트롤 버튼 공통 스타일 (3m/5m 프리셋과 동일: 둥근 사각형 cornerRadius 8)
struct CtrlButtonStyle: ViewModifier {
    var fg: Color
    var bg: Color
    func body(content: Content) -> some View {
        content
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(fg)
            .lineLimit(1)            // 한 줄로 (불러오기 등 줄바꿈 방지)
            // 텍스트·아이콘 내용 높이가 달라도 동일하게 보이도록 고정 크기
            .frame(maxWidth: .infinity)
            .frame(height: 30)
            .background(RoundedRectangle(cornerRadius: 8).fill(bg))
    }
}

// MARK: - Add Timer Row (inline quick-add inside list)
struct AddTimerRow: View {
    let onAdd: (TimeInterval, String) -> Void

    @ObservedObject private var presetStore = TimerPresetStore.shared
    @State private var isExpanded = false

    var body: some View {
        VStack(spacing: 8) {
            // 토글 버튼
            Button(action: { withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { isExpanded.toggle() } }) {
                HStack(spacing: 6) {
                    Image(systemName: isExpanded ? "minus" : "plus")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color.accentColor)
                        .frame(width: 18, height: 18)
                        .background(Circle().fill(Color.accentColor.opacity(0.12)))
                        .accessibilityHidden(true)
                    Text("Add Timer")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.accentColor)
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.accentColor.opacity(isExpanded ? 0.08 : 0.05))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .strokeBorder(Color.accentColor.opacity(0.2), lineWidth: 1)
                        )
                )
            }
            .buttonStyle(.plain)

            // 펼쳐지면 프리셋 버튼 표시
            if isExpanded {
                HStack(spacing: 8) {
                    ForEach(presetStore.usable) { preset in
                        Button(action: {
                            onAdd(preset.seconds, preset.label)
                            withAnimation { isExpanded = false }
                        }) {
                            Text(preset.label).modifier(PresetButtonStyle())
                        }
                        .buttonStyle(.plain)
                    }
                    PresetEditButton()
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.top, 4)
    }
}

// MARK: - Timer Widget View (floating display — 시간만 표시, 액션은 패널에서)
struct TimerWidgetView: View {
    @ObservedObject var entry: TimerEntry
    var onClose: (() -> Void)? = nil   // 있으면 호버 시 좌상단에 닫기 버튼 (위젯: 감추기, 윈도우: 창 닫기)
    @State private var isHovered = false
    @State private var finishPulse = false   // 완료 시 빨간 테두리 펄스
    // 카멜레온 모드용 — 이 뷰가 올라간 창과, 그 뒤 화면에서 읽어낸 팔레트
    @State private var hostWindow: NSWindow?
    @State private var sampledPalette: ChameleonPalette?
    // 1/4 지점 통과 피드백 — 지금 반짝이는 꼭짓점(1=25%, 2=50%, 3=75%)과 그 애니메이션 상태
    @State private var flashQuarter: Int?
    @State private var flashScale: CGFloat = 1
    @State private var flashOpacity: Double = 0
    @State private var flashTask: Task<Void, Never>?
    /// 마지막으로 지나간 1/4 구간. 되감기(초기화)로 줄어들 때는 반짝이지 않는다.
    @State private var lastQuarter = 0
    @State private var pulseTask: Task<Void, Never>? = nil
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    /// 완료 시 테두리가 깜빡이는 최대 횟수 (이후에는 고정 표시)
    private static let finishPulseCount = 5
    private static let finishPulseDuration: Double = 0.5

    // MARK: - Theme palette
    /// 카멜레온 모드에서 화면을 읽어 만든 팔레트. 아직 못 읽었으면 nil이고,
    /// 그동안(그리고 권한이 없을 때는 계속) 기존 시스템 테마로 그린다.
    private var chameleon: ChameleonPalette? {
        entry.theme == .chameleon ? sampledPalette : nil
    }

    private var isDark: Bool {
        if let chameleon { return chameleon.isDark }
        switch entry.theme {
        case .system:    return systemScheme == .dark
        case .light:     return false
        case .dark:      return true
        case .chameleon: return systemScheme == .dark   // 샘플링 전 임시
        }
    }
    private var bgColor: Color {
        if let chameleon { return chameleon.background }
        return isDark ? Color(red: 0.13, green: 0.13, blue: 0.14)
                      : Color(red: 0.98, green: 0.98, blue: 0.99)
    }
    /// 링·글자 색. 카멜레온 모드에서는 배경의 **보색**이다.
    private var textColor: Color {
        // 마무리가 임박하면 무엇보다 먼저 눈에 들어와야 한다.
        if isWarning { return adapted(Self.warningRed) }
        if let chameleon { return chameleon.accent }
        return isDark ? .white : .black
    }
    private var trackColor: Color {
        if let chameleon { return chameleon.track }
        return (isDark ? Color.white : Color.black).opacity(0.12)
    }

    private var ringColor: Color {
        if entry.isFinished { return adapted(Self.finishedRed) }
        // 경고는 뽀모도로 구간색보다 우선한다 — 휴식이 곧 끝난다는 것도 알아야 하기 때문.
        if isWarning { return adapted(Self.warningRed) }
        // 뽀모도로는 링 색으로 집중/휴식을 구분한다.
        if entry.isPomodoro { return phaseColor }
        return textColor.opacity(0.85)
    }

    private static let warningRed = Color(red: 0.95, green: 0.26, blue: 0.21)
    private static let finishedRed = Color(red: 1, green: 0.22, blue: 0.37)

    // MARK: - 종료 임박 경고

    /// VoiceOver 가 위젯을 한 번에 읽는 문장 — 이름 · 남은 시간 · 상태.
    private var accessibilitySummary: String {
        let remaining = L("a11y.timer.remaining", formatTime(entry.remaining))
        let state = entry.isFinished ? L("a11y.timer.finished")
            : isWarning ? "\(remaining), \(L("a11y.timer.almostUp"))"
            : remaining
        let name = entry.displayName
        return name.isEmpty ? state : "\(name), \(state)"
    }

    /// 완료 직전 구간인지 (기준표 → `Countdown.warningThreshold`).
    private var isWarning: Bool { entry.isWarning }

    /// 뽀모도로 구간 색. 카멜레온 모드에서는 대비가 확보된 값으로 바뀐다.
    private var phaseColor: Color { adapted(entry.phase.color) }

    /// 카멜레온 모드에서 **의미가 붙은 고정 색**(뽀모도로 구간색, 완료 빨강)을
    /// 배경 위에서 읽히도록 조정한다. 색상은 그대로 두고 채도·명도만 바뀌므로
    /// 집중이 붉은 계열, 휴식이 초록 계열이라는 구분은 유지된다.
    /// 조정하지 않으면 비슷한 색의 화면 위에서 링이 통째로 묻힌다.
    private func adapted(_ color: Color) -> Color {
        guard let chameleon else { return color }
        return chameleon.readable(NSColor(color))
    }

    var body: some View {
        GeometryReader { geo in
            // 정사각형 링: 너비/높이 중 작은 쪽에 맞춤
            let side = max(80, min(geo.size.width, geo.size.height))
            let scale = side / 200

            // 감추기 상태에서 위치 확인(peek) 중이면 점선 테두리만 보여줌
            let isHiddenPeek = entry.isWidgetHidden && entry.isLocating

            ZStack {
                backgroundShape
                    .frame(width: geo.size.width, height: geo.size.height)
                    .opacity(isHiddenPeek ? 0 : 1)

                // 링 + 시간 (위젯은 시간만 보여줌)
                ringContent(side: side, scale: scale)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .opacity(isHiddenPeek ? 0 : 1)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(accessibilitySummary)
                    // 경고 구간에 들어설 때 색이 툭 바뀌지 않도록 부드럽게 넘긴다.
                    .animation(.easeInOut(duration: 0.35), value: isWarning)

                // 위치 표시 점선 테두리 — 감춤 상태에서 행 hover 시에만
                RoundedRectangle(cornerRadius: 24)
                    .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 3, dash: [7, 5]))
                    .frame(width: geo.size.width, height: geo.size.height)
                    .opacity(isHiddenPeek ? 1 : 0)
                    .animation(.easeInOut(duration: 0.15), value: isHiddenPeek)

                // 완료 시각 피드백 — 빨간 테두리 펄스
                // 깜빡임이 끝나면 완전히 사라진다 (opacity 0) — 시선을 계속 붙잡지 않도록.
                if entry.isFinished {
                    RoundedRectangle(cornerRadius: 24)
                        .strokeBorder(Color(red: 1, green: 0.22, blue: 0.37),
                                      lineWidth: max(3, 6 * scale))
                        .frame(width: geo.size.width, height: geo.size.height)
                        .opacity(finishPulse ? 0.9 : 0)
                }

                // 리사이즈 그립 (호버 시 등장) — 드래그하면 윈도우 크기 조절
                if isHovered {
                    resizeHandle
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .transition(.opacity)
                }

                // 닫기 버튼 (호버 시 좌상단 — macOS 창의 닫기 버튼 자리)
                if isHovered, let onClose {
                    let center = closeButtonCenter(scale: scale)
                    WindowCloseButton(halo: bgColor, action: onClose)
                        .position(x: center, y: center)
                        .transition(.opacity)
                }
            }
        }
        .onHover { hovering in
            withAnimation { isHovered = hovering }
        }
        .modifier(WindowDraggable())
        .onChange(of: entry.isFinished) { _, finished in updatePulse(finished) }
        .onChange(of: entry.progress) { _, progress in handleQuarter(progress) }
        .onAppear {
            updatePulse(entry.isFinished)
            // 이미 진행 중인 타이머를 다시 열었을 때 지나간 구간이 몰아서 반짝이지 않도록 맞춰둔다.
            lastQuarter = Int(entry.progress * 4)
        }
        .onDisappear {
            pulseTask?.cancel(); pulseTask = nil
            flashTask?.cancel(); flashTask = nil
        }
        // 샘플링하려면 창의 화면상 위치가 필요한데 SwiftUI만으로는 알 수 없다.
        .background(WindowReader { window in
            if hostWindow !== window { hostWindow = window }
        })
        // 카멜레온 모드일 때만 도는 폴링 루프. 테마가 바뀌면 .task(id:)가 알아서 재시작한다.
        .task(id: entry.theme) { await runChameleonLoop() }
    }

    // MARK: - 1/4 지점 통과 피드백

    /// 진행률이 1/4 경계를 넘어설 때만 반짝인다.
    private func handleQuarter(_ progress: Double) {
        let quarter = Int(progress * 4)
        // 초기화·되감기로 진행률이 줄면 조용히 기준만 되돌린다.
        guard quarter > lastQuarter else {
            if quarter < lastQuarter { lastQuarter = quarter }
            return
        }
        lastQuarter = quarter
        // 100%(=4)는 완료 펄스가 따로 알려주므로 여기서는 다루지 않는다.
        guard (1...3).contains(quarter) else { return }
        flash(quarter)
    }

    private func flash(_ quarter: Int) {
        flashTask?.cancel()
        flashQuarter = quarter
        // 동작 줄이기: 튀어나왔다 퍼지는 크기 변화 없이 제자리에서 나타났다 사라지기만 한다.
        flashScale = reduceMotion ? 1 : 0.4
        flashOpacity = 0

        // 튀어나오고 → 잠깐 머물고 → 커지며 사라진다.
        withAnimation(reduceMotion ? .easeInOut(duration: 0.3) : .spring(response: 0.28, dampingFraction: 0.55)) {
            flashScale = 1
            flashOpacity = 1
        }
        flashTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 650_000_000)
            if Task.isCancelled { return }
            withAnimation(.easeOut(duration: 0.75)) {
                flashOpacity = 0
                if !reduceMotion { flashScale = 1.9 }
            }
            try? await Task.sleep(nanoseconds: 750_000_000)
            if Task.isCancelled { return }
            flashQuarter = nil
        }
    }

    /// 1/4 을 지나는 **그 순간 진행 선의 끝**이 놓이는 꼭짓점.
    ///
    /// 선은 `trim(from: 0, to: 1 - progress)` 라 끝점이 경로를 거슬러 물러난다.
    /// 진행이 25% 면 끝점은 경로의 75% 지점에 있으므로, 점을 진행률과 같은 쪽
    /// (1/4=우상단)에 찍으면 선 끝과 반대 방향으로 돌아 어긋나 보인다.
    ///   진행 25% → 좌하단, 50% → 우하단, 75% → 우상단
    ///
    /// 꼭짓점은 모서리 호의 한가운데(대각선 지점)라 각 변에서 `r × (1 − √2/2)` 안쪽이다.
    private static func vanishingPoint(quarter: Int, innerSide: CGFloat, radius: CGFloat) -> CGPoint {
        let r = min(radius, innerSide / 2)
        let d = r * (1 - CGFloat(2).squareRoot() / 2)
        switch quarter {
        case 1:  return CGPoint(x: d, y: innerSide - d)              // 25% → 좌하단
        case 2:  return CGPoint(x: innerSide - d, y: innerSide - d)  // 50% → 우하단
        default: return CGPoint(x: innerSide - d, y: d)              // 75% → 우상단
        }
    }

    /// 1/4 점 색 — 회색 계열.
    ///
    /// 처음엔 앰버를 썼지만, 밝은 배경에서 대비를 맞추려고 명도를 낮추면 갈색이 된다.
    /// 무채색은 그런 변질이 없다. 다만 진행 선(검정/흰색)과 구분돼야 하므로
    /// 검정·흰색으로 튀지 않고 **중간 회색에 최대한 가까운** 값을 고른다.
    private var quarterDotColor: Color {
        if let chameleon { return chameleon.readableGray() }
        return isDark ? Color(white: 0.78) : Color(white: 0.42)
    }

    // MARK: - Chameleon
    /// 창 뒤 화면색을 주기적으로 읽어 팔레트를 갱신한다.
    /// 카멜레온 모드가 아니면 즉시 끝나고, 읽은 색은 기존 테마 대신 쓰인다.
    private func runChameleonLoop() async {
        guard entry.theme == .chameleon else {
            sampledPalette = nil
            return
        }
        // 모드로 들어오는 순간 권한을 확인한다 — 없으면 시스템 프롬프트가 뜬다.
        await ChameleonSampler.shared.ensureAuthorization()

        while !Task.isCancelled {
            if let window = hostWindow {
                // 자기 자신을 포함한 타이머 창 전부를 캡처에서 뺀다.
                // 빠뜨리면 자기가 칠한 색을 다시 읽어 칠하는 피드백 루프가 생긴다.
                let excluded = NoteManager.shared.allTimerWindows()
                if let color = await ChameleonSampler.shared.averageColorBehind(window, excluding: excluded) {
                    let palette = ChameleonPalette(background: color)
                    withAnimation(.easeInOut(duration: 0.45)) { sampledPalette = palette }
                }
            }
            // 0.9초 주기 — 발표 중 슬라이드가 넘어가는 속도에는 충분하고
            // 매 프레임 캡처하는 것에 비하면 배터리 부담이 거의 없다.
            try? await Task.sleep(nanoseconds: 900_000_000)
        }
    }

    // 완료 시 빨간 테두리 펄스 애니메이션 시작/정지
    // 최대 finishPulseCount 회만 깜빡인 뒤 테두리를 완전히 지운다 — 발표 중 시선을 계속 붙잡지 않도록.
    private func updatePulse(_ finished: Bool) {
        pulseTask?.cancel()
        pulseTask = nil

        guard finished else {
            withAnimation(.easeInOut(duration: 0.2)) { finishPulse = false }
            return
        }

        // 동작 줄이기: 깜박이는 대신 빨간 테두리를 그대로 켜 둔다.
        if reduceMotion {
            finishPulse = true
            return
        }

        finishPulse = false
        let step = Self.finishPulseDuration
        let nanos = UInt64(step * 1_000_000_000)

        pulseTask = Task { @MainActor in
            for _ in 0..<Self.finishPulseCount {
                withAnimation(.easeInOut(duration: step)) { finishPulse = true }
                try? await Task.sleep(nanoseconds: nanos)
                if Task.isCancelled { return }

                withAnimation(.easeInOut(duration: step)) { finishPulse = false }
                try? await Task.sleep(nanoseconds: nanos)
                if Task.isCancelled { return }
            }
            // 깜빡임 종료 — 테두리를 남기지 않고 꺼진 상태로 끝낸다.
            // 루프 마지막 단계가 이미 false이므로 별도 처리 없이 그대로 둔다.
        }
    }

    // MARK: - Resize handle (우하단)
    // 시각 표시는 SwiftUI(우하단 모서리 모양), 실제 리사이즈는 OS 이벤트 추적 루프를 도는 투명 NSView가 담당.
    private var resizeHandle: some View {
        ZStack(alignment: .bottomTrailing) {
            // 투명 핸들: mouseDown 시 trackEvents로 네이티브 레이트의 리사이즈 수행.
            // 창 모서리까지 빈틈없이 닿아야 한다 — 틈을 두면 그 부분은
            // 창 이동 영역(WindowDraggable)이라 리사이즈 대신 창이 끌려간다.
            NativeResizeHandle()

            CornerGrip()
                .stroke(style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                .foregroundStyle(.secondary)
                .frame(width: 13, height: 13)
                .padding(9)          // 그립 그림만 안쪽으로 — 히트 영역은 모서리까지 유지
                .allowsHitTesting(false)
        }
        // 히트 영역 48×48. 이 바깥은 전부 창 이동 영역(WindowDraggable)이라
        // 빗나가면 리사이즈가 아니라 "창 이동"이 되고, 그러면 좌상단이 마우스를 따라 움직인다.
        // 33이면 둥근 모서리에서 빗나가기 쉬워 키웠다. (그림은 여전히 13×13)
        .frame(width: 48, height: 48)
        .help("Drag to resize")
    }

    // MARK: - Background
    private var backgroundShape: some View {
        RoundedRectangle(cornerRadius: 24)
            .fill(bgColor)
    }

    // MARK: - Ring + Time (scale에 비례)
    /// 링의 선 두께, 창 가장자리에서 링 중심선까지의 거리, 모서리 반지름.
    private static func ringMetrics(scale: CGFloat) -> (lineWidth: CGFloat, inset: CGFloat, radius: CGFloat) {
        let lineWidth = max(4, 10 * scale)
        // 배경(cornerRadius 24)과 동심을 이루도록 인셋만큼 반지름을 줄인다.
        let inset = lineWidth / 2 + max(3, 7 * scale)
        return (lineWidth, inset, max(6, 24 - inset))
    }

    /// 닫기 버튼 중심 (좌상단에서 x, y 같은 거리).
    ///
    /// 링의 출발점(0%, 좌상단 꼭짓점의 대각선 지점)에 올린다. 기본 크기 200pt 에서 이 점은
    /// (15.5, 15.5) 로 macOS 창의 닫기 버튼 중심 (16, 16) 과 거의 같다 — 그래서 늘 닫기 버튼이
    /// 있던 자리에 나타나면서도, 링과 어긋나 겹치지 않고 링을 여미는 걸쇠처럼 보인다.
    /// 창이 커지면 링을 따라 안쪽으로 들어간다. 작은 창에서는 둥근 모서리 밖으로
    /// 삐져나가지 않도록 14 에서 멈춘다.
    private func closeButtonCenter(scale: CGFloat) -> CGFloat {
        let ring = Self.ringMetrics(scale: scale)
        let cornerInset = ring.radius * (1 - CGFloat(2).squareRoot() / 2)
        return max(14, ring.inset + cornerInset)
    }

    private func ringContent(side: CGFloat, scale: CGFloat) -> some View {
        let (lineWidth, inset, radius) = Self.ringMetrics(scale: scale)

        return ZStack {
            RoundedRectProgress(cornerRadius: radius)
                .stroke(trackColor, style: StrokeStyle(lineWidth: lineWidth, lineJoin: .round))

            RoundedRectProgress(cornerRadius: radius)
                .trim(from: 0, to: max(0, 1 - entry.progress))
                .stroke(ringColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
                .animation(.linear(duration: 1), value: entry.progress)

            // 1/4 지점을 지나는 순간 그 꼭짓점에서 점이 튀었다가 사라진다.
            // 숫자를 읽지 않아도 "방금 4분의 1이 지났다"가 눈에 걸리게 하는 장치다.
            if let quarter = flashQuarter {
                Circle()
                    .fill(quarterDotColor)
                    .frame(width: max(8, 17 * scale), height: max(8, 17 * scale))
                    .scaleEffect(flashScale)
                    .opacity(flashOpacity)
                    .position(Self.vanishingPoint(quarter: quarter,
                                                  innerSide: max(1, side - inset * 2),
                                                  radius: radius))
                    .allowsHitTesting(false)
            }

            VStack(spacing: 4) {
                // 윤곽선으로 옮기면서 내부가 통째로 비었으므로 숫자를 크게 쓴다 (38 → 52).
                // 창이 작아도 넘치지 않도록 한 줄 고정 + 축소 허용.
                Text(formatTime(entry.remaining))
                    .font(.system(size: max(18, 52 * scale), weight: .bold, design: .rounded))
                    .foregroundStyle(textColor)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .contentTransition(.numericText(countsDown: true))
                    .animation(.linear(duration: 0.3), value: entry.remaining)

                // '곧 끝남'·'끝남' 은 빨간색으로 알린다 — 색 구별을 켠 사람에게는 표시도 함께.
                if differentiateWithoutColor, isWarning || entry.isFinished {
                    Image(systemName: entry.isFinished ? "bell.fill" : "exclamationmark.triangle.fill")
                        .font(.system(size: max(9, 14 * scale), weight: .bold))
                        .foregroundStyle(textColor)
                }

                // 뽀모도로는 실행 중에도 현재 구간을 계속 보여준다 — 남은 시간만으로는
                // 지금이 집중인지 휴식인지 알 수 없기 때문.
                if entry.isPomodoro {
                    HStack(spacing: 3) {
                        Image(systemName: entry.phase.icon)
                            .font(.system(size: max(8, 10 * scale), weight: .bold))
                        Text("\(entry.phase.title) · #\(entry.cycleNumber)")
                            .font(.system(size: max(9, 12 * scale), weight: .semibold))
                            .leeoRolling(entry.cycleNumber)
                    }
                    .foregroundStyle(phaseColor)
                    .lineLimit(1)
                } else if !entry.isRunning && !entry.name.isEmpty {
                    Text(entry.name)
                        .font(.system(size: max(9, 11 * scale), weight: .medium))
                        .foregroundStyle(textColor.opacity(0.6))
                        .lineLimit(1)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: entry.isRunning)
            .animation(.easeInOut(duration: 0.25), value: entry.phase)
            // 숫자가 윤곽선에 닿지 않도록 선 두께만큼 안쪽으로
            .padding(.horizontal, lineWidth + max(4, 8 * scale))
        }
        .padding(inset)
    }

    private func formatTime(_ t: TimeInterval) -> String {
        let h = Int(t) / 3600
        let m = (Int(t) % 3600) / 60
        let s = Int(t) % 60
        return h > 0
            ? String(format: "%d:%02d:%02d", h, m, s)
            : String(format: "%02d:%02d", m, s)
    }
}

// MARK: - 응원 부탁 순간

/// 팁을 부탁할 순간 — 끝까지 마친 발표 수(시간 안에 끝난 타이머 · 끝까지 읽은 원고, `LeeoEngagement` 가 센다). 큰 것부터.
enum StickyTipMoments {
    static let talks = [30, 10, 3]

    static func reached(talks count: Int) -> [LeeoTipMoment] {
        talks.filter { count >= $0 }.map {
            LeeoTipMoment(id: "talks.\($0)", message: L("tip.talks", count))
        }
    }

    static var reachedNow: [LeeoTipMoment] { reached(talks: LeeoEngagement.shared.significantEventCount) }
}
