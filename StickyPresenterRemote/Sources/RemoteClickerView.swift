import SwiftUI
import LeeoKit

// MARK: - 새 짜임: 발표용 리모컨
//
// 설정 ▸ 앞으로 만들 기능 ▸ 새 디자인 미리 써 보기(`design.new`)를 켰을 때만 보인다. 기본은 꺼짐이고,
// 꺼져 있으면 RemoteApp.swift 의 지금 화면(`TimerRemoteRow` 목록)이 그대로 선다.
// 모두에게 낼 때 로드맵 항목을 `.shipped` 로 옮기고 지금 화면 쪽 코드를 지운다.
//
// 본보기는 손에 쥐는 발표용 리모컨이다. 단추가 서너 개뿐이라 화면을 보지 않고 누른다.
// 그래서 화면에는 남은 시간과 단추 셋(시작 · 일시정지, 30초 빼기, 30초 더하기)만 두고,
// 발표 전에 한 번 만지는 것(크기 · 테마 · 위치 · 초기화 · 감추기 · 정렬 · 삭제 · 새 타이머)은
// 오른쪽 위 메뉴 하나로 옮겼다. 타이머가 여럿이면 옆으로 넘긴다.

struct RemoteClickerView: View {
    @EnvironmentObject private var client: RemoteClient
    @ObservedObject private var pro = RemotePro.shared
    @Environment(\.foldLayout) private var fold
    @State private var selectedID: UUID?
    @State private var showsPosition = false

    /// 지금 보고 있는 타이머. 고른 것이 Mac 에서 지워졌으면 첫 타이머로 돌아간다.
    private var current: RemoteTimer? {
        client.timers.first { $0.id == selectedID } ?? client.timers.first
    }

    private var selection: Binding<UUID> {
        Binding(get: { current?.id ?? UUID() }, set: { selectedID = $0 })
    }

    var body: some View {
        TabView(selection: selection) {
            ForEach(client.timers) { timer in
                // 펼친 아이폰 듀오에서는 남은 시간이 위 판(RemoteStatusPane)에 서므로 여기서는 단추만.
                ClickerPage(timer: timer,
                            showsReadout: !fold.isUnfolded,
                            hasPageDots: client.timers.count > 1)
                    .tag(timer.id)
            }
        }
        .tabViewStyle(.page)
        .indexViewStyle(.page(backgroundDisplayMode: .always))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let current { moreMenu(current) }
            }
        }
        .sheet(isPresented: $showsPosition) {
            if let id = current?.id { PositionSheet(timerID: id) }
        }
    }

    // MARK: 메뉴

    private func moreMenu(_ timer: RemoteTimer) -> some View {
        Menu {
            Section {
                Button {
                    client.send(.reset(timer.id))
                } label: {
                    Label("초기화", systemImage: "arrow.counterclockwise")
                }
                Button {
                    client.send(.toggleHidden(timer.id))
                } label: {
                    Label(timer.isHidden ? String(localized: "표시") : String(localized: "감추기"),
                          systemImage: timer.isHidden ? "eye" : "eye.slash")
                }
                Button {
                    client.send(.align(timer.id))
                } label: {
                    Label("정렬", systemImage: "rectangle.righthalf.inset.filled")
                }
            }

            Section {
                if pro.allows(.appearance) {
                    Picker(selection: Binding(get: { timer.size },
                                              set: { client.send(.setSize(timer.id, $0)) })) {
                        Text(verbatim: "S").tag("S")
                        Text(verbatim: "M").tag("M")
                        Text(verbatim: "L").tag("L")
                    } label: {
                        Label("창 크기", systemImage: "arrow.up.left.and.arrow.down.right")
                    }
                    .pickerStyle(.menu)

                    // 누를 때마다 다음 테마로. 본체가 열지 않은 테마(카멜레온)는 Mac 이 건너뛴다.
                    Button {
                        client.send(.cycleTheme(timer.id))
                    } label: {
                        Image(systemName: "paintpalette")
                        Text("테마 바꾸기")
                        Text(timer.themeName)
                    }
                } else {
                    lockedItem(.appearance)
                }

                if pro.allows(.position) {
                    Button {
                        showsPosition = true
                    } label: {
                        Label("타이머 창 위치", systemImage: "arrow.up.and.down.and.arrow.left.and.right")
                    }
                    .disabled(timer.placement == nil)
                } else {
                    lockedItem(.position)
                }
            }

            Section {
                Menu {
                    ForEach(RemotePreset.all) { preset in
                        Button(preset.label) { preset.add(with: client) }
                    }
                } label: {
                    Label("새 타이머", systemImage: "plus")
                }
            }

            Section {
                Button(role: .destructive) {
                    client.send(.remove(timer.id))
                } label: {
                    Label("삭제", systemImage: "trash")
                }
            }
        } label: {
            Label("더 보기", systemImage: "ellipsis.circle")
        }
    }

    /// Pro 가 아니면 그 조작 이름에 자물쇠를 달아 두고, 누르면 그 조작을 짚은 페이월을 연다.
    private func lockedItem(_ feature: RemoteProFeature) -> some View {
        Button {
            pro.paywall = feature
        } label: {
            Image(systemName: "lock")
            Text(feature.title)
            Text("Pro에서 열려요")
        }
    }
}

// MARK: - 타이머 한 장

private struct ClickerPage: View {
    @EnvironmentObject private var client: RemoteClient
    let timer: RemoteTimer
    let showsReadout: Bool
    let hasPageDots: Bool

    /// 화면을 보지 않고 누르므로, 눌렸다는 것을 손끝으로 알린다.
    @State private var presses = 0

    var body: some View {
        VStack(spacing: 14) {
            if showsReadout { readout }

            // 가장 자주 누르는 단추가 가장 크다 — 남는 높이를 모두 쓴다.
            Button {
                // 멈춰 있던 타이머를 시작하는 것만 '만족했을 법한 행동'으로 센다.
                if !timer.isRunning { LeeoEngagement.shared.registerSignificantEvent() }
                client.send(.toggleRun(timer.id))
                presses += 1
            } label: {
                Image(systemName: timer.isRunning ? "pause.fill" : "play.fill")
                    .font(.system(size: 76, weight: .bold))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .foregroundStyle(RemotePalette.stickyInk)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: 28))
            .accessibilityLabel(timer.isRunning ? String(localized: "일시정지") : String(localized: "시작"))

            HStack(spacing: 14) {
                stepButton("gobackward.30", label: String(localized: "30초 빼기")) {
                    client.send(.subtractSeconds(timer.id))
                }
                stepButton("goforward.30", label: String(localized: "30초 더하기")) {
                    client.send(.addSeconds(timer.id))
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        // 타이머가 여럿이면 맨 아래에 쪽 점이 선다. 단추가 그 밑에 깔리지 않게 비킨다.
        .padding(.bottom, hasPageDots ? 52 : 16)
        .sensoryFeedback(.impact, trigger: presses)
    }

    private func stepButton(_ symbol: String, label: String,
                            action: @escaping () -> Void) -> some View {
        Button {
            action()
            presses += 1
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 34, weight: .medium))
                .frame(maxWidth: .infinity, minHeight: 84)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.roundedRectangle(radius: 22))
        .accessibilityLabel(label)
    }

    // MARK: 남은 시간

    private var readout: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                if timer.isPomodoro, let phase = timer.phaseTitle {
                    Text(verbatim: "\(phase) · #\(timer.cycleNumber)")
                } else {
                    Text(timer.name)
                }
                if timer.isFinished {
                    Text("완료")
                        .foregroundStyle(RemotePalette.laser)
                } else if timer.isHidden {
                    Label("감춤", systemImage: "eye.slash.fill")
                }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .lineLimit(1)

            VStack(spacing: 10) {
                Text(timer.clockText)
                    .font(.system(size: 88, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    // 1시간이 넘으면 자릿수가 늘어난다. 줄바꿈 대신 줄여서 한 줄을 지킨다.
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .contentTransition(.numericText(countsDown: true))
                    .animation(.linear(duration: 0.3), value: timer.remaining)
                ProgressView(value: timer.progress)
                    .tint(timer.isFinished ? RemotePalette.laser : .accentColor)
            }
            // "05:00" 을 "오 콜론 영영" 처럼 읽지 않게 한 문장으로 묶는다.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("남은 시간")
            .accessibilityValue(timer.spokenRemaining)
        }
        .padding(.bottom, 6)
    }
}

// MARK: - 위치 옮기기

/// 메뉴의 '타이머 창 위치' 가 여는 판. 지금 화면에서는 타이머 줄마다 늘 떠 있던 것이다.
private struct PositionSheet: View {
    @EnvironmentObject private var client: RemoteClient
    @Environment(\.dismiss) private var dismiss
    let timerID: UUID

    private var timer: RemoteTimer? { client.timers.first { $0.id == timerID } }

    var body: some View {
        NavigationStack {
            VStack {
                if let timer {
                    WidgetPositionPad(desktop: client.desktop,
                                      placement: timer.placement,
                                      isHidden: timer.isHidden,
                                      maxHeight: 240) { x, y in
                        client.send(.moveWidget(timer.id, x: x, y: y))
                        MoveWidgetTip.hasMovedWidget = true
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(20)
            .navigationTitle("타이머 창 위치")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    // 세로로 서는 툴바(아이폰 듀오)에서는 아이콘 없는 아이템이 사라진다.
                    Button { dismiss() } label: { Label("닫기", systemImage: "xmark") }
                }
            }
        }
        .presentationDetents([.medium])
        // 옮기던 타이머가 Mac 에서 지워지면 판도 할 일이 없다.
        .onChange(of: timer == nil) { _, gone in if gone { dismiss() } }
    }
}

// MARK: - 프리셋

/// 새 타이머 프리셋. 이름은 Mac 앱의 프리셋과 **같은 표기**를 쓴다 — 여기서 "5분"으로 만들면
/// Mac 목록과 알림 센터 위젯에 "5m"과 "5분"이 섞여 보인다.
struct RemotePreset: Identifiable {
    let label: LocalizedStringKey
    let name: String
    let seconds: Double
    var id: String { name }

    static let all: [RemotePreset] = [
        .init(label: "3분", name: "3m", seconds: 180),
        .init(label: "5분", name: "5m", seconds: 300),
        .init(label: "10분", name: "10m", seconds: 600),
        .init(label: "15분", name: "15m", seconds: 900),
    ]

    @MainActor
    func add(with client: RemoteClient) {
        client.send(.addPreset(seconds: seconds, name: name))
        LeeoEngagement.shared.registerSignificantEvent()
    }
}

// MARK: - 타이머 글자

extension RemoteTimer {
    /// "08:42" · 한 시간이 넘으면 "1:08:42".
    var clockText: String {
        let total = wholeSeconds(remaining)
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s)
                     : String(format: "%02d:%02d", m, s)
    }

    var spokenRemaining: String {
        let time = Duration.seconds(wholeSeconds(remaining))
            .formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide))
        return String(localized: "\(time), \(Int(progress * 100))% 진행")
    }

    var themeName: String {
        switch theme {
        case "light":     String(localized: "밝게")
        case "dark":      String(localized: "어둡게")
        case "chameleon": String(localized: "카멜레온")
        default:          String(localized: "시스템")
        }
    }
}
