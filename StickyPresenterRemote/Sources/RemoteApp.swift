import SwiftUI
import UIKit
import LeeoKit
import TipKit

@main
struct StickyPresenterRemoteApp: App {
    @StateObject private var client = RemoteClient()
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(RemoteOnboardingView.seenKey) private var hasSeenOnboarding = false

    init() {
        // 페이월 전부터 쓰던 기기인지 맨 먼저 적는다 — 아래 · RemoteClient 가 리모컨 기록을 새로 쓰기 전에.
        // 사용량 기록 · 크래시 진단 · 익명 사용 통계 · 원격 킬스위치. 실패해도 리모컨 동작에는 영향이 없다.
        LeeoKit.bootstrap(RemoteSpec.self, flags: RemoteFlag.self)
        #if DEBUG
        // 스크린샷에는 팁 풍선·첫 실행 안내가 끼면 안 된다.
        if UserDefaults.standard.string(forKey: "screenshotDemo") != nil {
            Tips.hideAllTipsForTesting()
            UserDefaults.standard.set(true, forKey: RemoteOnboardingView.seenKey)
        }
        #endif
        // 사용 팁. 표시 빈도·닫힘 기억은 TipKit 이 맡는다.
        try? Tips.configure()
        // 첫 실행 안내가 생기기 전에 이미 Mac 과 짝을 맺은 사람에게는 안내를 띄우지 않는다.
        let defaults = UserDefaults.standard
        if defaults.string(forKey: "remote.pairedHostID") != nil {
            defaults.set(true, forKey: RemoteOnboardingView.seenKey)
        }
    }

    var body: some Scene {
        WindowGroup {
            RemoteRootView()
                .environmentObject(client)
                // Pro 권한 · 상품. 팁도 같은 스토어가 불러오고, 끝나지 않은 팁을 마저 센다.
                .task { await RemotePro.shared.refresh() }
                // Apple Watch 와 잇는다 — 워치의 남은 시간 · 진동 · 버튼이 이 리모컨을 거쳐 Mac 에 닿는다.
                .task { WatchRelay.shared.start(with: client) }
                // 첫 실행에는 안내를 마친 뒤에 찾기를 시작한다 — 로컬 네트워크 허용 질문이
                // 찾기와 함께 뜨므로, 무엇을 왜 묻는지 먼저 알려 준다.
                .onAppear { if hasSeenOnboarding { client.start() } }
                .onChange(of: scenePhase) { _, phase in
                    // 백그라운드에서 세션을 붙들고 있으면 iOS 가 곧 끊어버리고,
                    // 복귀했을 때 죽은 세션으로 계속 시도하게 된다. 깨끗이 끊고 다시 찾는다.
                    switch phase {
                    case .active:
                        if hasSeenOnboarding { client.start() }
                        Task { await RemotePro.shared.refresh() }
                    case .background: client.stop()
                    default:          break
                    }
                }
                .fullScreenCover(isPresented: Binding(
                    get: { !hasSeenOnboarding },
                    set: { if !$0 { hasSeenOnboarding = true } }
                )) {
                    RemoteOnboardingView {
                        hasSeenOnboarding = true
                        client.start()
                    }
                    // 펼친 아이폰 듀오에서는 아래 판에만 선다. 접혀 있으면 그대로.
                    .foldConfined()
                }
                // 아이폰 듀오: 접힘을 재서 아래로 흘린다. 시트 · 알림창도 접힌 선을 비킨다.
                // 첫 실행 안내(fullScreenCover)까지 접힘을 받도록 맨 바깥에 건다.
                .foldAware()
        }
    }
}

// MARK: - Root

/// 시트로 여는 참가자용 타이머.
struct ParticipantTimer: Identifiable {
    let id = UUID()
    let invite: ClipInvite
}

struct RemoteRootView: View {
    @EnvironmentObject private var client: RemoteClient
    @ObservedObject private var inbox = RemoteIntentInbox.shared
    @ObservedObject private var pro = RemotePro.shared
    /// 구독 중인 사람에게 6개월째와 갱신 7일 전에 한 번씩 서는 '구독 졸업' 평생가 (→ LeeoGraduation).
    @State private var showsGraduation = false
    @AppStorage(RemoteOnboardingView.seenKey) private var hasSeenOnboarding = false
    @State private var showSettings = false
    /// 진행자가 보낸 타이머 링크 — 앱이 깔려 있으면 앱 클립 대신 여기서 연다 (→ ClipCountdownView).
    @State private var participantTimer: ParticipantTimer?
    @Environment(\.foldLayout) private var fold
    /// 설정 ▸ 앞으로 만들 기능 ▸ 새 디자인 미리 써 보기. 기본은 꺼짐 (→ RemoteClickerView.swift).
    @AppStorage(LeeoPreview.key("design.new")) private var newDesign = false

    var body: some View {
        NavigationStack {
            // 아이폰 듀오를 펴면(이 앱은 세로 고정) 아래 판은 리모컨 손잡이, 위 판은 Mac 에서 도는 타이머 현황.
            // 접혀 있거나 보통 아이폰이면 아래 판만, 곧 지금 화면 그대로다.
            FoldSplitView {
                content
            } result: {
                RemoteStatusPane()
            }
                .navigationTitle("")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { showSettings = true } label: {
                            Image(systemName: "gearshape")
                        }
                        .accessibilityLabel("설정")
                    }
                    ToolbarItem(placement: .topBarTrailing) { statusDot }
                }
                .safeAreaInset(edge: .bottom) { pendingBanner }
        }
        .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
            if let invite = ClipInvite(url: activity.webpageURL) { participantTimer = ParticipantTimer(invite: invite) }
        }
        // 앱 클립에서 본 타이머가 아직 돌고 있으면, 앱을 받아 처음 열 때 이어서 보여 준다.
        .onAppear { if let invite = ClipInvite.takeFromClip() { participantTimer = ParticipantTimer(invite: invite) } }
        .sheet(item: $participantTimer) { ClipCountdownView(invite: $0.invite).presentationDragIndicator(.visible) }
        .sheet(isPresented: $showSettings) {
            RemoteSettingsView(onShowIntro: {
                client.stop()
                hasSeenOnboarding = false
            })
        }
        // 잠긴 조작을 누르면 그 조작을 짚은 페이월이 선다. 발표를 넘기는 조작은 잠그지 않는다.
        .sheet(item: $pro.paywall) { RemotePaywallView(feature: $0) }
        // 할인 기간이면 앱을 연 뒤 한 번 할인 배너를 띄운다. 단추는 요금제를 연다 (LeeoKit).
        .leeoSaleBanner { pro.paywall = .appearance }
        .sheet(isPresented: $showsGraduation) {
            LeeoGraduationOfferView(graduate: pro.product(RemoteProducts.graduate)) {
                await pro.didPurchase()
            }
        }
        // 발표 중에는 띄우지 않는다 — Mac 과 떨어져 있을 때만.
        .onChange(of: pro.graduationIsDue) { _, due in offerGraduationIfDue(due) }
        .onAppear { offerGraduationIfDue(pro.graduationIsDue) }
        // 조건이 맞으면(몇 번 써 보고 타이머를 시작해 본 뒤) 한 번 "즐겁게 쓰고 계신가요?" 를 묻는다.
        .leeoSatisfactionCheck(RemoteSpec.self)
        // 개발자가 보낸 의견에 답장하면, 앱이 앞으로 올 때 답장을 시트로 보여 준다 (LeeoKit).
        .leeoFeedbackReplyNotice(RemoteSpec.self)
        // 유료가 되면 콘페티, 모든 사용자에게 한 번은 감사 (LeeoKit — 판정은 LeeoStore 가 저절로 한다).
        .leeoCelebrations(appName: "Remote Controller")
        // 단축어로 맡겨 둔 명령은 Mac 과 붙는 순간 보낸다.
        .onChange(of: client.isConnected) { _, _ in
            flushPendingCommands()
            offerGraduationIfDue(pro.graduationIsDue)
        }
        .onChange(of: inbox.queue.isEmpty) { _, _ in flushPendingCommands() }
    }

    private func offerGraduationIfDue(_ due: Bool) {
        guard due, !client.isConnected, !showsGraduation, !showSettings else { return }
        LeeoGraduation.markOffered()
        showsGraduation = true
    }

    private func flushPendingCommands() {
        guard client.isConnected, !inbox.queue.isEmpty else { return }
        for command in inbox.drain() {
            client.send(command)
        }
        LeeoEngagement.shared.registerSignificantEvent()
    }

    /// 단축어로 시작한 타이머가 연결을 기다리는 중이라는 것. 안 보이면 왜 아무 일도 없는지 모른다.
    @ViewBuilder
    private var pendingBanner: some View {
        if !inbox.queue.isEmpty, !client.isConnected {
            HStack(spacing: 10) {
                ProgressView()
                Text("Mac에 연결되면 타이머를 시작합니다")
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button("취소") { inbox.cancel() }
                    .font(.footnote.weight(.semibold))
            }
            .padding(12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
    }

    @ViewBuilder
    private var content: some View {
        if !client.isConnected {
            DisconnectedView()
        } else if client.timers.isEmpty {
            EmptyTimersView()
        } else if newDesign {
            RemoteClickerView()
        } else {
            List {
                ForEach(client.timers) { timer in
                    // 위치 판 팁은 첫 타이머에만 — 같은 풍선이 줄마다 뜨지 않게.
                    Section {
                        TimerRemoteRow(timer: timer,
                                       role: fold.isUnfolded ? .controls : .full,
                                       showsMoveTip: timer.id == client.timers.first?.id)
                    }
                }
                Section("새 타이머") {
                    PresetRow()
                        .padding(.vertical, 4)
                }
            }
            .listSectionSpacing(.compact)
        }
    }

    /// 연결 상태는 점 하나로만 알린다.
    /// 상태 문구까지 툴바에 넣으면 기기 이름이 길 때 제목을 밀어내고 잘린다.
    ///
    /// 붙어 있을 때만 눌리는 메뉴가 된다 — 짝을 푸는 곳이 여기 말고는 없고,
    /// 연결 상태를 보는 자리와 연결을 끊는 자리가 같은 편이 찾기 쉽다.
    @ViewBuilder
    private var statusDot: some View {
        if case .connected(let name) = client.status {
            Menu {
                Section(name) {
                    Button(role: .destructive) {
                        client.unpair()
                    } label: {
                        Label("연결 해제하고 다시 고르기", systemImage: "xmark.circle")
                    }
                }
            } label: {
                statusLabel(name)
            }
        } else {
            statusLabel(nil)
        }
    }

    private func statusLabel(_ name: String?) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(client.isConnected ? RemotePalette.live : RemotePalette.laser)
                .frame(width: 8, height: 8)
            if let name {
                Text(name)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: 110, alignment: .trailing)
            }
        }
        // 점의 색만으로는 VoiceOver 가 상태를 읽지 못한다.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name.map { String(localized: "\($0)에 연결됨") } ?? String(localized: "연결 안 됨"))
    }
}

// MARK: - 아이폰 듀오 위 판

/// 펼친 아이폰 듀오의 위 판(결과 쪽). Mac 에서 지금 무엇이 어떻게 떠 있나.
/// 접혀 있으면 서지 않는다. 남은 시간과 위치판은 아래 판 줄에서 빠지고 여기로 온다.
struct RemoteStatusPane: View {
    @EnvironmentObject private var client: RemoteClient

    var body: some View {
        Group {
            if !client.isConnected {
                ContentUnavailableView("연결 안 됨", systemImage: "desktopcomputer")
            } else if client.timers.isEmpty {
                ContentUnavailableView("실행 중인 타이머 없음", systemImage: "timer")
            } else {
                ScrollView {
                    VStack(spacing: 12) {
                        ForEach(client.timers) { timer in
                            TimerRemoteRow(timer: timer, role: .status,
                                           showsMoveTip: timer.id == client.timers.first?.id)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .background(Color(.secondarySystemGroupedBackground),
                                            in: RoundedRectangle(cornerRadius: 16))
                        }
                    }
                    .padding(16)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
    }
}

// MARK: - Empty

/// 연결은 됐는데 타이머가 하나도 없을 때.
///
/// `ContentUnavailableView` 의 `actions` 슬롯을 쓰다 걷어냈다. 그 슬롯은 폭을 좁게 잡아
/// (402pt 화면에서 230pt 남짓) 프리셋 4개를 넣으면 글자 크기를 조금만 키워도
/// "10분" 이 "1…" 로 잘린다. 버튼이 화면 폭을 다 쓰게 하려면 직접 짜는 수밖에 없다.
/// 생김새는 `DisconnectedView` 의 머리말과 같은 방식이라 둘이 따로 놀지 않는다.
struct EmptyTimersView: View {
    var body: some View {
        // 글자를 크게 쓰면 프리셋이 한 열로 내려가면서 화면보다 길어진다.
        // 화면 높이만큼을 최소 높이로 준 뒤 스크롤에 담으면, 들어갈 때는 가운데 정렬로 보이고
        // 넘칠 때만 스크롤이 생긴다 (`DisconnectedView` 가 스크롤을 쓰는 것과 같은 이유).
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: 12) {
                    Image(systemName: "timer")
                        .font(.system(size: 46, weight: .light))
                        .foregroundStyle(.tertiary)

                    Text("실행 중인 타이머 없음")
                        .font(.title3.weight(.semibold))

                    PresetRow()
                        .padding(.top, 8)
                }
                .multilineTextAlignment(.center)
                // 글자를 키우면 안내 문구가 두 줄로 흐른다. 잘리지 않게 세로로 늘어나도록 둔다.
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 24)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity, minHeight: geo.size.height - 48)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

// MARK: - Disconnected

/// 아직 붙지 않았을 때. 하는 일이 둘이다.
///
/// 1. **주변 Mac 을 고르게 한다.** 예전에는 찾는 족족 자동으로 붙어서, 같은 Wi-Fi 에 Mac 이
///    여러 대면 옆 사람 Mac 에 붙는 일이 생겼다. 이제 고르는 건 사람이 한다.
/// 2. **하나도 못 찾았을 때 무엇을 확인해야 하는지 알려준다.** MultipeerConnectivity 는
///    실패해도 원인을 알려주지 않아서, 상태 문구만 띄우면 사용자가 손댈 곳을 찾지 못한다.
///
/// 목록이 비었을 때만 점검표를 보여준다 — Mac 이 이미 보이는데 "Wi-Fi 를 확인하세요" 를
/// 같이 띄우면 정작 눌러야 할 목록에서 눈을 뗀다.
struct DisconnectedView: View {
    @EnvironmentObject private var client: RemoteClient
    @State private var pairingTarget: RemoteClient.DiscoveredHost?
    @AppStorage(LeeoPreview.key("design.new")) private var newDesign = false

    private struct Check: Identifiable {
        let id = UUID()
        let symbol: String
        let title: String
        let detail: String
    }

    private var checks: [Check] {
        [
            Check(symbol: "menubar.arrow.up.rectangle",
                  title: String(localized: "Mac에서 StickyPresenter가 켜져 있나요?"),
                  detail: String(localized: "메뉴 막대에 타이머 아이콘이 보여야 합니다. 창을 모두 닫아도 앱은 메뉴 막대에 남아 있습니다.")),
            Check(symbol: "wifi",
                  title: String(localized: "두 기기가 같은 Wi-Fi인가요?"),
                  detail: String(localized: "네트워크가 다르거나 게스트 Wi-Fi에 붙어 있으면 서로를 찾지 못합니다.")),
            Check(symbol: "lock.shield",
                  title: String(localized: "iPhone의 로컬 네트워크 접근을 허용했나요?"),
                  detail: String(localized: "설정 → 개인정보 보호 및 보안 → 로컬 네트워크에서 Remote Controller를 켜주세요.")),
            Check(symbol: "desktopcomputer",
                  title: String(localized: "Mac에서도 허용이 필요할 수 있어요"),
                  detail: String(localized: "시스템 설정 → 개인정보 보호 및 보안 → 로컬 네트워크에서 StickyPresenter를 확인하세요.")),
            Check(symbol: "network.badge.shield.half.filled",
                  title: String(localized: "VPN을 쓰고 있나요?"),
                  detail: String(localized: "VPN이 켜져 있으면 같은 네트워크의 기기를 찾지 못할 수 있습니다. 잠시 꺼보세요."))
        ]
    }

    private var hasHosts: Bool { !client.discovered.isEmpty }

    var body: some View {
        Group {
            if newDesign { nativeList } else { legacyBody }
        }
        .sheet(item: $pairingTarget) { host in
            PairingSheet(host: host)
        }
    }

    // MARK: 새 짜임 — 시스템 목록
    //
    // 손으로 그린 카드 대신 시스템 목록 하나. 큰 머리 그림을 빼고, 점검표는 처음부터 띄우지 않는다 —
    // 보통 1~2초면 Mac 이 보이므로 10초 넘게 안 보이거나 연결에 실패했을 때만 선다.

    private var nativeList: some View {
        List {
            if let message = client.pairingError {
                Section {
                    Label {
                        Text(message).font(.footnote)
                    } icon: {
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundStyle(RemotePalette.laser)
                    }
                }
            }

            Section {
                if hasHosts {
                    ForEach(client.discovered) { host in
                        nativeHostRow(host)
                    }
                } else {
                    HStack(spacing: 12) {
                        Text(headerTitle)
                        Spacer(minLength: 0)
                        if isFailed {
                            Image(systemName: "exclamationmark.triangle")
                                .foregroundStyle(RemotePalette.laser)
                        } else {
                            ProgressView()
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            } header: {
                if hasHosts { Text(headerTitle) }
            } footer: {
                Text(subtitle)
            }

            if !hasHosts, isFailed || client.isSearchSlow {
                Section("확인해 보세요") {
                    ForEach(checks) { check in
                        Label {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(check.title)
                                    .font(.subheadline.weight(.medium))
                                Text(check.detail)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: check.symbol)
                        }
                    }
                    Button {
                        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                        UIApplication.shared.open(url)
                    } label: {
                        Label("iPhone 설정 열기", systemImage: "gear")
                    }
                }
            }
        }
    }

    private func nativeHostRow(_ host: RemoteClient.DiscoveredHost) -> some View {
        Button {
            client.pairingError = nil
            pairingTarget = host
        } label: {
            HStack(spacing: 12) {
                Label {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(host.name)
                            .foregroundStyle(.primary)
                        if let subtitle = hostSubtitle(host) {
                            Text(subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                } icon: {
                    Image(systemName: "desktopcomputer")
                }
                Spacer(minLength: 0)
                if isConnecting(to: host) {
                    ProgressView()
                } else if host.isPairable {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .contentShape(Rectangle())
        }
        .disabled(!host.isPairable)
    }

    // MARK: 지금 화면

    private var legacyBody: some View {
        ScrollView {
            VStack(spacing: 22) {
                header
                if let message = client.pairingError {
                    errorBanner(message)
                }
                if hasHosts {
                    hostList
                } else {
                    checklist
                    settingsButton
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
    }

    private var header: some View {
        VStack(spacing: 10) {
            Image(systemName: headerSymbol)
                .font(.system(size: 42, weight: .light))
                // 삼항으로 섞으면 Color 와 계층 스타일의 타입이 달라 컴파일되지 않는다.
                .foregroundStyle(isFailed ? AnyShapeStyle(RemotePalette.laser) : AnyShapeStyle(.tertiary))
                .symbolEffect(.pulse, isActive: !isFailed && !hasHosts)

            Text(headerTitle)
                .font(.title3.weight(.semibold))

            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 28)
    }

    private var headerSymbol: String {
        if isFailed { return "exclamationmark.triangle" }
        return hasHosts ? "desktopcomputer" : "wifi.slash"
    }

    private var headerTitle: String {
        if isFailed { return String(localized: "연결할 수 없습니다") }
        return hasHosts ? String(localized: "연결할 Mac 고르기") : String(localized: "Mac을 찾는 중")
    }

    /// 제목이 이미 할 말을 했으므로 상태 문구를 그대로 되풀이하지 않는다.
    /// 상태마다 제목이 담지 못하는 정보만 덧붙인다.
    private var subtitle: String {
        switch client.status {
        case .connecting(let name):
            return String(localized: "\(name)에 연결하는 중입니다")
        case .failed(let message):
            return message
        case .searching:
            if hasHosts {
                return String(localized: "Mac 메뉴 막대의 타이머 아이콘 → Remote 에 뜬 4자리 코드가 필요합니다")
            }
            // 보통 1~2초면 보인다. 그보다 길면 기다려도 나타나지 않는 경우가 대부분이라
            // 계속 "찾는 중" 만 돌리지 말고 아래 점검표로 눈을 돌리게 한다.
            return client.isSearchSlow
                ? String(localized: "10초 넘게 Mac이 보이지 않습니다. 아래 항목을 위에서부터 하나씩 확인해 주세요.")
                : String(localized: "주변에서 StickyPresenter가 켜진 Mac을 찾고 있습니다")
        case .connected:
            return ""
        }
    }

    private var isFailed: Bool {
        if case .failed = client.status { return true }
        return false
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundStyle(RemotePalette.laser)
            Text(message)
                .font(.footnote)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    // MARK: 주변 Mac 목록

    private var hostList: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(client.discovered.enumerated()), id: \.element.id) { index, host in
                if index > 0 {
                    Divider().padding(.leading, 36)
                }
                hostRow(host)
            }
        }
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private func hostRow(_ host: RemoteClient.DiscoveredHost) -> some View {
        Button {
            client.pairingError = nil
            pairingTarget = host
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "desktopcomputer")
                    .font(.body)
                    .foregroundStyle(host.isPairable ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                    .frame(width: 24)

                VStack(alignment: .leading, spacing: 3) {
                    Text(host.name)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                    if let subtitle = hostSubtitle(host) {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                // 기기 이름이 길면 두 줄로 흐른다. 잘리지 않게 세로로 늘어나도록 둔다.
                .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)

                if isConnecting(to: host) {
                    ProgressView()
                } else if host.isPairable {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!host.isPairable)
    }

    /// 코드가 필요하다는 말은 머리말과 코드 입력 화면이 한다 — 여기서는 그 밖의 사정만 적는다.
    private func hostSubtitle(_ host: RemoteClient.DiscoveredHost) -> String? {
        guard host.isPairable else { return String(localized: "Mac 앱 업데이트가 필요합니다") }
        if isConnecting(to: host) { return String(localized: "연결하는 중…") }
        if let hostID = host.hostID, hostID == client.pairedHostID { return String(localized: "지난번에 연결한 Mac") }
        return nil
    }

    private func isConnecting(to host: RemoteClient.DiscoveredHost) -> Bool {
        if case .connecting(let name) = client.status { return name == host.name }
        return false
    }

    // MARK: 못 찾았을 때

    private var checklist: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("확인해 보세요")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.bottom, 12)

            ForEach(Array(checks.enumerated()), id: \.element.id) { index, check in
                if index > 0 {
                    Divider().padding(.vertical, 12)
                }
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: check.symbol)
                        .font(.body)
                        .foregroundStyle(.tint)
                        .frame(width: 24, alignment: .center)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(check.title)
                            .font(.subheadline.weight(.medium))
                        Text(check.detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    // 두 줄 이상으로 흐르는 설명이 잘리지 않게 한다.
                    .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 0)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private var settingsButton: some View {
        Button {
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
            UIApplication.shared.open(url)
        } label: {
            Label("iPhone 설정 열기", systemImage: "gear")
                .frame(maxWidth: .infinity, minHeight: 38)
        }
        .buttonStyle(.bordered)
    }
}

// MARK: - Pairing

/// 고른 Mac 의 4자리 코드를 받는 화면.
///
/// 코드를 한 번 넣으면 Mac 이 이 리모컨을 기억하므로, 다음 발표부터는 이 화면을 볼 일이 없다.
/// 그래서 입력을 짧게 끝내는 데만 집중한다 — 열자마자 숫자 패드가 올라오고, 4자리가 차면
/// 버튼이 켜진다.
struct PairingSheet: View {
    @EnvironmentObject private var client: RemoteClient
    @Environment(\.dismiss) private var dismiss

    let host: RemoteClient.DiscoveredHost

    @State private var code = ""
    @FocusState private var isCodeFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                VStack(spacing: 8) {
                    Image(systemName: "desktopcomputer")
                        .font(.system(size: 38, weight: .light))
                        .foregroundStyle(.tint)
                    Text(host.name)
                        .font(.title3.weight(.semibold))
                        .multilineTextAlignment(.center)
                    Text("Mac 메뉴 막대의 타이머 아이콘을 누르고 **Remote** 안의 **Pairing Code** 를 입력하세요.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 24)

                TextField("0000", text: $code)
                    .keyboardType(.numberPad)
                    // `.oneTimeCode` 는 넣지 않는다 — 이 코드는 문자로 오지 않는데
                    // 자동 채우기가 엉뚱한 인증번호를 들이민다.
                    .multilineTextAlignment(.center)
                    // 자릿수를 눈으로 세기 좋게 넓게 벌린다. 고정폭이라 숫자가 바뀌어도 흔들리지 않는다.
                    .font(.system(size: 40, weight: .semibold, design: .rounded))
                    .kerning(10)
                    .focused($isCodeFocused)
                    // 자리표시 "0000" 을 "영 영 영 영" 으로 읽지 않게 칸의 이름을 준다.
                    .accessibilityLabel("연결 코드")
                    .onChange(of: code) { _, newValue in
                        // 숫자 패드로도 붙여넣기가 들어온다. 들어오는 대로 걸러 4자리로 맞춘다.
                        let cleaned = PairingCode.normalized(newValue)
                        if cleaned != newValue { code = cleaned }
                    }
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(Color(.secondarySystemGroupedBackground))
                    )

                if let message = client.pairingError {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(RemotePalette.laser)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Button {
                    isCodeFocused = false
                    client.connect(to: host, code: code)
                } label: {
                    Text(isConnecting ? String(localized: "연결하는 중…") : String(localized: "연결"))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(RemotePalette.stickyInk)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!PairingCode.isComplete(code) || isConnecting)

                Spacer(minLength: 0)
            }
            .padding(20)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("연결 코드")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    // 세로로 서는 툴바(아이폰 듀오)에서는 아이콘 없는 아이템이 사라진다.
                    Button { dismiss() } label: { Label("취소", systemImage: "xmark") }
                }
            }
        }
        .onAppear { isCodeFocused = true }
        // 붙는 순간 이 화면은 할 일이 끝났다. 사용자가 닫을 때까지 기다릴 이유가 없다.
        .onChange(of: client.isConnected) { _, connected in
            if connected { dismiss() }
        }
    }

    private var isConnecting: Bool {
        if case .connecting = client.status { return true }
        return false
    }
}

// MARK: - Presets

struct PresetRow: View {
    @EnvironmentObject private var client: RemoteClient

    /// 버튼 하나가 글자를 자르지 않고 담을 수 있는 최소 폭.
    /// `@ScaledMetric` 이라 글자 크기 설정을 따라 같이 커진다 — 이게 핵심이다.
    /// 고정값이면 큰 글자에서도 4개가 한 줄에 남아 "10분" 이 "1…" 로 잘린다.
    @ScaledMetric(relativeTo: .subheadline) private var minButtonWidth: CGFloat = 74

    /// (버튼에 보일 글자, 타이머 이름, 초).
    /// 이름은 Mac 앱의 프리셋과 **같은 표기**를 쓴다 — 여기서 "5분"으로 만들면
    /// Mac 목록과 알림 센터 위젯에 "5m"과 "5분"이 섞여 보인다.
    private static let presets: [(label: LocalizedStringKey, name: String, seconds: Double)] =
        [("3분", "3m", 180), ("5분", "5m", 300), ("10분", "10m", 600), ("15분", "15m", 900)]

    var body: some View {
        // 들어갈 만큼만 한 줄에 놓고 나머지는 다음 줄로 접는다.
        // 기본 글자 크기면 4개가 한 줄, 크게 키우면 2×2, 더 키우면 한 열로 내려간다.
        // 억지로 한 줄에 맞춰 글자를 줄이면 결국 읽을 수 없게 되는데,
        // 프리셋은 눌러야 하는 버튼이라 줄 수를 늘리더라도 읽히는 쪽이 먼저다.
        LazyVGrid(columns: [GridItem(.adaptive(minimum: minButtonWidth), spacing: 8)],
                  spacing: 8) {
            ForEach(Self.presets, id: \.name) { preset in
                Button {
                    client.send(.addPreset(seconds: preset.seconds, name: preset.name))
                    LeeoEngagement.shared.registerSignificantEvent()
                    Task { await MoveWidgetTip.controlled.donate() }
                } label: {
                    Text(preset.label)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 34)
                }
                .buttonStyle(.bordered)
            }
        }
        .disabled(!client.isConnected)
    }
}

// MARK: - Timer Row

struct TimerRemoteRow: View {
    /// 한 줄에 무엇을 담나. 아이폰 듀오를 펴면 한 타이머가 접힌 선 양쪽에 나뉘어 선다.
    enum Role {
        /// 접혀 있거나 보통 아이폰: 전부.
        case full
        /// 펼친 아래 판(고르는 쪽): 누르는 것만.
        case controls
        /// 펼친 위 판(결과 쪽): 남은 시간과 Mac 화면 위치. 위치판은 크게.
        case status
    }

    @EnvironmentObject private var client: RemoteClient
    @ObservedObject private var pro = RemotePro.shared
    let timer: RemoteTimer
    var role: Role = .full
    var showsMoveTip = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            if role != .controls { timeAndProgress }
            if role != .status {
                transport
                sizePicker
            }
            if role != .controls { positionPad }
            if role != .status { secondaryActions }
        }
        .padding(.vertical, 6)
    }

    // MARK: 머리말

    private var header: some View {
        HStack(spacing: 8) {
            if timer.isPomodoro, let phase = timer.phaseTitle {
                Label("\(phase) · #\(timer.cycleNumber)", systemImage: "brain.head.profile")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tint)
            } else {
                Text(timer.name)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            // 참가자 휴대폰에 남은 시간 — 링크를 열면 앱 없이 크게 뜬다 (→ Shared/ClipInvite.swift). 무료.
            if role != .status, !timer.isFinished {
                ShareLink(item: participantLink.url, message: Text("남은 시간을 내 폰에서 크게 볼 수 있어요.")) {
                    Image(systemName: "person.2.wave.2")
                        .font(.caption.weight(.semibold))
                }
                .accessibilityLabel("참가자에게 보여 주기")
            }
            if timer.isFinished {
                Text("완료")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(RemotePalette.stickyInk)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(RemotePalette.laser))
            } else if timer.isHidden {
                Label("감춤", systemImage: "eye.slash.fill")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.tertiary)
            }
        }
        .lineLimit(1)
    }

    /// 지금 남은 시간으로 만든 참가자용 링크. 뽀모도로는 지금 구간 이름을 싣는다.
    private var participantLink: ClipInvite {
        let name = timer.isPomodoro ? [timer.name, timer.phaseTitle ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
                                    : timer.name
        return ClipInvite(name: name, remaining: timer.remaining, total: timer.target, isRunning: timer.isRunning)
    }

    // MARK: 남은 시간

    private var timeAndProgress: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(format(timer.remaining))
                .font(.system(size: 48, weight: .bold, design: .rounded))
                .monospacedDigit()
                // 1시간이 넘으면 자릿수가 늘어난다. 줄바꿈 대신 줄여서 한 줄을 지킨다.
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText(countsDown: true))
                .animation(.linear(duration: 0.3), value: timer.remaining)
            ProgressView(value: timer.progress)
                .tint(timer.isFinished ? RemotePalette.laser : .accentColor)
        }
        // "05:00" 을 "오 콜론 영영" 처럼 읽지 않게 한 문장으로 묶는다.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("남은 시간")
        .accessibilityValue(spokenRemaining)
    }

    private var spokenRemaining: String {
        let time = Duration.seconds(wholeSeconds(timer.remaining))
            .formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide))
        return String(localized: "\(time), \(Int(timer.progress * 100))% 진행")
    }

    // MARK: 재생 제어

    private var transport: some View {
        HStack(spacing: 10) {
            // 아이콘으로 두면 좁은 화면에서도 글자가 깨지지 않고 뜻이 바로 읽힌다.
            circleButton("gobackward.30", label: String(localized: "30초 빼기")) {
                client.send(.subtractSeconds(timer.id))
            }

            Button {
                // 멈춰 있던 타이머를 시작하는 것만 '만족했을 법한 행동'으로 센다.
                if !timer.isRunning { LeeoEngagement.shared.registerSignificantEvent() }
                client.send(.toggleRun(timer.id))
                Task { await MoveWidgetTip.controlled.donate() }
            } label: {
                Image(systemName: timer.isRunning ? "pause.fill" : "play.fill")
                    .font(.title3)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(RemotePalette.stickyInk)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityLabel(timer.isRunning ? String(localized: "일시정지") : String(localized: "시작"))

            circleButton("goforward.30", label: String(localized: "30초 더하기")) {
                client.send(.addSeconds(timer.id))
            }
        }
    }

    private func circleButton(_ symbol: String, label: String,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.title3)
                .frame(width: 56, height: 44)
        }
        .buttonStyle(.bordered)
        .accessibilityLabel(label)
    }

    // MARK: 창 크기

    private var sizePicker: some View {
        HStack(spacing: 10) {
            // 세그먼트 컨트롤이라 버튼 세 개를 나란히 두는 것보다 폭을 적게 먹고
            // 현재 선택도 한눈에 보인다.
            Picker("창 크기", selection: sizeBinding) {
                Text("S").tag("S")
                Text("M").tag("M")
                Text("L").tag("L")
            }
            .pickerStyle(.segmented)

            // 누를 때마다 다음 테마로. 본체가 열지 않은 테마(카멜레온)는 Mac 이 건너뛴다.
            Button {
                client.send(.cycleTheme(timer.id))
            } label: {
                Image(systemName: "paintpalette")
                    .frame(width: 44, height: 24)
            }
            .buttonStyle(.bordered)
            .accessibilityLabel("테마 바꾸기")
            .accessibilityValue(themeName)
        }
        .proLocked(.appearance)
    }

    private var themeName: String {
        switch timer.theme {
        case "light":     String(localized: "밝게")
        case "dark":      String(localized: "어둡게")
        case "chameleon": String(localized: "카멜레온")
        default:          String(localized: "시스템")
        }
    }

    /// 선택 즉시 Mac 으로 명령을 보낸다. 실제 값은 다음 상태 갱신 때 되돌아온다.
    private var sizeBinding: Binding<String> {
        Binding(
            get: { timer.size },
            set: { client.send(.setSize(timer.id, $0)) }
        )
    }

    // MARK: 창 위치

    @ViewBuilder
    private var positionPad: some View {
        let pad = WidgetPositionPad(desktop: client.desktop,
                                    placement: timer.placement,
                                    isHidden: timer.isHidden,
                                    maxHeight: role == .status ? 220 : 150) { x, y in
            client.send(.moveWidget(timer.id, x: x, y: y))
            MoveWidgetTip.hasMovedWidget = true
        }
        if !pro.allows(.position) {
            pad.proLocked(.position)
        } else if showsMoveTip {
            pad.popoverTip(MoveWidgetTip(), arrowEdge: .bottom)
        } else {
            pad
        }
    }

    // MARK: 보조 동작

    private var secondaryActions: some View {
        HStack(spacing: 8) {
            actionButton(String(localized: "초기화"), systemImage: "arrow.counterclockwise") {
                client.send(.reset(timer.id))
            }
            actionButton(timer.isHidden ? String(localized: "표시") : String(localized: "감추기"),
                         systemImage: timer.isHidden ? "eye" : "eye.slash") {
                client.send(.toggleHidden(timer.id))
            }
            actionButton(String(localized: "정렬"), systemImage: "rectangle.righthalf.inset.filled") {
                client.send(.align(timer.id))
            }
            actionButton(String(localized: "삭제"), systemImage: "trash", role: .destructive) {
                client.send(.remove(timer.id))
            }
        }
    }

    private func actionButton(_ title: String, systemImage: String,
                              role: ButtonRole? = nil,
                              action: @escaping () -> Void) -> some View {
        Button(role: role, action: action) {
            VStack(spacing: 3) {
                Image(systemName: systemImage)
                    .font(.callout)
                Text(title)
                    .font(.caption2)
                    // 네 개가 한 줄에 들어가므로 줄바꿈을 막고 필요하면 살짝 줄인다.
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, minHeight: 40)
            // 시스템 빨강은 회색 단추 위에서 3:1 남짓이라 지우기도 대비가 맞는 레이저 주홍으로.
            .foregroundStyle(role == .destructive ? AnyShapeStyle(RemotePalette.laser) : AnyShapeStyle(.tint))
        }
        .buttonStyle(.bordered)
    }

    private func format(_ t: TimeInterval) -> String {
        let total = wholeSeconds(t)
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s)
                     : String(format: "%02d:%02d", m, s)
    }
}

// MARK: - Pro 잠금

private struct ProLock: ViewModifier {
    let feature: RemoteProFeature
    @ObservedObject private var pro = RemotePro.shared

    init(_ feature: RemoteProFeature) { self.feature = feature }

    func body(content: Content) -> some View {
        if pro.allows(feature) {
            content
        } else {
            // 무엇이 잠겼는지 보이게 흐리게 두고, 위에 안내 한 줄. 누르면 그 조작을 짚은 페이월.
            content
                .opacity(0.35)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .overlay {
                    Button { pro.paywall = feature } label: {
                        Label("Pro에서 열려요", systemImage: "lock.fill")
                            .font(.body.weight(.semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(.regularMaterial, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(feature.title)
                    .accessibilityHint(String(localized: "Pro에서 열려요"))
                }
        }
    }
}

extension View {
    /// Pro 가 아니면 흐리게 잠그고 "Pro에서 열려요" 한 줄을 얹는다.
    func proLocked(_ feature: RemoteProFeature) -> some View { modifier(ProLock(feature)) }
}

// MARK: - Widget Position Pad

/// Mac 의 **화면 배치 전체**를 손바닥만 하게 옮겨 그린 판.
/// 안의 사각형을 끌면 Mac 의 타이머 창이 따라 움직이고, 화면이 여러 대면 그 사이를 넘어간다.
///
/// 방향 버튼으로 조금씩 미는 방식도 생각했지만, 발표 중에는 "저 슬라이드를 가리니까
/// 왼쪽 아래로" 나 "빔프로젝터 쪽으로" 같은 판단을 한 번에 끝내야 한다.
/// 배치를 축소해 보여주고 찍게 하면 어디로 가는지 **미리 보이고**, 한 번의 드래그로 끝난다.
///
/// 좌표 규약은 `RemotePlacement` 와 동일 — 창 **중심**의 정규화 위치, y 는 위에서 아래로,
/// 기준은 화면 한 대가 아니라 데스크탑 전체다.
struct WidgetPositionPad: View {
    let desktop: RemoteDesktop?
    let placement: RemotePlacement?
    let isHidden: Bool
    var maxHeight: CGFloat = 150
    let onMove: (Double, Double) -> Void

    /// 드래그하는 동안에는 손가락을 따라가는 이 값이 판을 그린다.
    /// Mac 이 보내오는 위치만 믿고 그리면 왕복 시간만큼 사각형이 뒤늦게 따라와 끈적하게 느껴진다.
    @State private var pending: CGPoint?
    @State private var pendingSince = Date.distantPast
    @State private var isDragging = false
    @State private var lastSent = Date.distantPast

    /// 드래그 중 매 프레임 보내면 초당 60개가 나간다. 창 하나 옮기는 데 그만큼 필요하지 않고,
    /// 세션이 밀리면 오히려 늦게 도착한다. 20Hz 면 눈으로는 이어져 보인다.
    private static let sendInterval: TimeInterval = 1.0 / 20.0

    /// 화면 배치를 모를 때 그릴 기본값 — 노트북 한 대 모양.
    private var screens: [RemoteScreen] {
        let known = desktop?.screens ?? []
        guard known.isEmpty else { return known }
        return [RemoteScreen(id: 0, x: 0, y: 0, width: 1, height: 1, isMain: true)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text("위치")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Text(hint)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            GeometryReader { geo in
                pad(in: geo.size)
            }
            // 끌기는 VoiceOver 로 할 수 없다. 대신 자리 이름으로 옮기는 동작을 준다.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("타이머 창 위치")
            .accessibilityValue(hint)
            .accessibilityAction(named: Text("왼쪽 위로 옮기기")) { moveInCurrentScreen(0.0, 0.0) }
            .accessibilityAction(named: Text("오른쪽 위로 옮기기")) { moveInCurrentScreen(1.0, 0.0) }
            .accessibilityAction(named: Text("가운데로 옮기기")) { moveInCurrentScreen(0.5, 0.5) }
            .accessibilityAction(named: Text("왼쪽 아래로 옮기기")) { moveInCurrentScreen(0.0, 1.0) }
            .accessibilityAction(named: Text("오른쪽 아래로 옮기기")) { moveInCurrentScreen(1.0, 1.0) }
            // 실제 배치 비율 그대로 — 판의 구석이 데스크탑의 구석과 같은 자리를 뜻해야 한다.
            .aspectRatio(CGFloat(desktop?.aspect ?? 16.0 / 10.0), contentMode: .fit)
            .frame(maxWidth: .infinity, maxHeight: maxHeight)
        }
        .onChange(of: placementPoint) { _, incoming in
            guard !isDragging, let pending, let incoming else { return }
            let matched = abs(incoming.x - pending.x) < 0.02 && abs(incoming.y - pending.y) < 0.02
            // 어긋난 채로 계속 붙들고 있으면 판이 영영 틀린 자리를 그린다.
            // Mac 이 다르게 판단했다면(창이 화면보다 커서 더 세게 잘렸다든지) 잠깐 뒤 Mac 을 따른다.
            if matched || Date().timeIntervalSince(pendingSince) > 0.6 { self.pending = nil }
        }
    }

    /// 화면이 여러 대일 때는 지금 어느 화면에 있는지가 위치보다 먼저 궁금하다.
    private var hint: String {
        guard placement != nil else { return String(localized: "위젯 창 없음") }
        let all = desktop?.screens ?? []
        guard all.count > 1, let id = placement?.screenID else { return String(localized: "끌어서 옮기기") }
        return String(localized: "화면 \(id + 1)/\(all.count) · 끌어서 옮기기")
    }

    // MARK: 판

    private func pad(in size: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            // 화면 사이의 틈은 배경 없이 비워 둔다 — 배치가 그대로 보여야
            // 어느 쪽이 빔프로젝터인지 한눈에 알아본다.
            Color.clear

            ForEach(screens) { screen in
                screenRect(screen, in: size)
            }

            if let placement {
                widget(placement, in: size)
            }
        }
        // 사각형 위가 아니라 판 아무 데나 찍어도 그 자리로 간다 — 정확히 사각형을 짚을 필요가 없다.
        .contentShape(Rectangle())
        .gesture(drag(in: size))
        .opacity(placement == nil ? 0.5 : 1)
        .allowsHitTesting(placement != nil)
    }

    private func screenRect(_ screen: RemoteScreen, in size: CGSize) -> some View {
        let rect = CGRect(x: CGFloat(screen.x) * size.width,
                          y: CGFloat(screen.y) * size.height,
                          width: CGFloat(screen.width) * size.width,
                          height: CGFloat(screen.height) * size.height)
        return ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(.tertiarySystemFill))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(Color(.separator), lineWidth: 1)
                )
            // 메뉴 막대가 있는 화면에만 얇은 띠를 그린다.
            // 위아래 구분이자, 어느 쪽이 주 화면인지 알려주는 표시이기도 하다.
            if screen.isMain {
                Rectangle()
                    .fill(Color(.separator).opacity(0.6))
                    .frame(height: 3)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .frame(width: rect.width, height: rect.height)
        .offset(x: rect.minX, y: rect.minY)
    }

    private func widget(_ placement: RemotePlacement, in size: CGSize) -> some View {
        let center = clamp(pending ?? CGPoint(x: placement.x, y: placement.y), placement)
        // 큰 화면을 여러 대 이어 붙이면 창 비율이 아주 작아진다. 손가락으로 짚을 수는 있어야 해서
        // 그릴 때만 최소 크기를 준다 — 자르기 계산에는 실제 비율을 그대로 쓴다(Mac 과 같은 값).
        let w = max(20, CGFloat(placement.widthRatio) * size.width)
        let h = max(16, CGFloat(placement.heightRatio) * size.height)

        return RoundedRectangle(cornerRadius: 4)
            // 감춰둔 위젯은 옅게 + 점선 — 지금 화면에 안 보이는 창을 옮기고 있다는 걸 알려준다.
            .fill(Color.accentColor.opacity(isHidden ? 0.18 : 0.8))
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(Color.accentColor,
                                  style: StrokeStyle(lineWidth: 1.5, dash: isHidden ? [3, 2] : []))
            )
            .frame(width: w, height: h)
            .shadow(color: .black.opacity(isDragging ? 0.25 : 0), radius: 4, y: 2)
            .scaleEffect(isDragging ? 1.08 : 1)
            .animation(.spring(duration: 0.2), value: isDragging)
            // 드래그 중에는 애니메이션을 걸지 않는다 — 손가락보다 늦게 따라오면 끈적하게 느껴진다.
            .animation(isDragging ? nil : .easeOut(duration: 0.2), value: center)
            .position(x: center.x * size.width, y: center.y * size.height)
    }

    // MARK: 제스처

    private func drag(in size: CGSize) -> some Gesture {
        // minimumDistance 0 — 톡 찍기만 해도 그 자리로 보낸다. 끌어서 옮기는 것과 같은 경로.
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                isDragging = true
                let point = normalized(value.location, in: size)
                pending = point
                pendingSince = Date()
                let now = Date()
                guard now.timeIntervalSince(lastSent) >= Self.sendInterval else { return }
                lastSent = now
                onMove(Double(point.x), Double(point.y))
            }
            .onEnded { value in
                isDragging = false
                let point = normalized(value.location, in: size)
                pending = point
                pendingSince = Date()
                // 마지막 자리는 스로틀과 무관하게 반드시 보낸다 —
                // 여기서 걸러버리면 손을 뗀 위치와 창의 위치가 영영 어긋난다.
                lastSent = Date()
                onMove(Double(point.x), Double(point.y))
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
    }

    // MARK: 손쉬운 사용

    /// 지금 창이 있는 화면 안의 상대 위치(0…1)로 옮긴다. 화면 가장자리 값은 `clamp` 가
    /// 창 크기만큼 안으로 들여 주므로 Mac 이 하는 계산과 같은 자리에 멈춘다.
    private func moveInCurrentScreen(_ fx: Double, _ fy: Double) {
        guard let placement else { return }
        let current = CGPoint(x: placement.x, y: placement.y)
        guard let screen = screen(nearest: current) else { return }
        let target = clamp(CGPoint(x: screen.x + screen.width * fx,
                                   y: screen.y + screen.height * fy), placement)
        onMove(Double(target.x), Double(target.y))
    }

    // MARK: 좌표

    private var placementPoint: CGPoint? {
        placement.map { CGPoint(x: $0.x, y: $0.y) }
    }

    private func normalized(_ location: CGPoint, in size: CGSize) -> CGPoint {
        guard size.width > 0, size.height > 0 else { return .zero }
        return CGPoint(x: min(1, max(0, location.x / size.width)),
                       y: min(1, max(0, location.y / size.height)))
    }

    /// 창이 화면 밖으로 반쯤 걸치지 않게, **가리킨 지점이 속한 화면 안으로** 자른다.
    /// Mac 쪽(`NoteManager.moveWidget`)이 하는 것과 같은 계산이라 손을 뗀 자리와
    /// 창이 멈추는 자리가 어긋나지 않는다. 데스크탑 전체로 자르면 화면 사이 빈 구석에
    /// 창을 놓게 되어 아무 화면에도 안 보이게 된다.
    private func clamp(_ point: CGPoint, _ placement: RemotePlacement) -> CGPoint {
        guard let screen = screen(nearest: point) else { return point }
        let halfW = CGFloat(placement.widthRatio) / 2
        let halfH = CGFloat(placement.heightRatio) / 2
        let minX = CGFloat(screen.x) + halfW
        let maxX = CGFloat(screen.x + screen.width) - halfW
        let minY = CGFloat(screen.y) + halfH
        let maxY = CGFloat(screen.y + screen.height) - halfH
        // 창이 화면보다 크면 min 이 max 를 넘어선다. 그때는 왼쪽 위에 붙인다 (Mac 과 동일).
        return CGPoint(x: min(max(point.x, minX), max(minX, maxX)),
                       y: min(max(point.y, minY), max(minY, maxY)))
    }

    /// 그 점을 품은 화면. 배치에 따라 어느 화면에도 속하지 않는 틈이 생기므로,
    /// 없으면 가장 가까운 화면을 고른다 (Mac 의 `ScreenMap.screen(nearest:)` 와 같은 규칙).
    private func screen(nearest point: CGPoint) -> RemoteScreen? {
        let all = screens
        if let hit = all.first(where: { rect(of: $0).contains(point) }) { return hit }
        return all.min { distance(point, rect(of: $0)) < distance(point, rect(of: $1)) }
    }

    private func rect(of screen: RemoteScreen) -> CGRect {
        CGRect(x: screen.x, y: screen.y, width: screen.width, height: screen.height)
    }

    private func distance(_ point: CGPoint, _ rect: CGRect) -> CGFloat {
        // 정규화 좌표는 가로·세로를 각각 데스크탑 폭·높이로 나눈 값이라 눈금이 서로 다르다.
        // 가로에 비율을 곱해 실제 거리 비로 되돌린 뒤 비교해야 Mac(`ScreenMap.screen(nearest:)`)과
        // **같은 화면**을 고른다. 안 맞추면 화면 사이 틈에 놓았을 때 판과 창이 다른 화면을 가리킨다.
        let aspect = CGFloat(desktop?.aspect ?? 1)
        let dx = max(rect.minX - point.x, 0, point.x - rect.maxX) * aspect
        let dy = max(rect.minY - point.y, 0, point.y - rect.maxY)
        return dx * dx + dy * dy      // 비교만 하므로 제곱근은 생략
    }
}

// MARK: - 색

/// 리모컨의 색. 앱 아이콘의 포스트잇 노랑을 중심으로, 모든 글자는 바탕 대비 4.5:1(고대비 7:1) 이상.
/// 각 색은 Assets 에 라이트 · 고대비 · 다크 · 다크 고대비 네 모양이 있다.
/// 앱 색(포스트잇 노랑)은 AccentColor 로 두어 `.tint` · `.accentColor` 가 그대로 따른다.
enum RemotePalette {
    /// 앱 색 위의 글자 · 아이콘. 라이트는 흰색, 다크는 짙은 갈색 — 다크의 밝은 노랑 위에는 흰 글자가 읽히지 않는다.
    static let stickyInk = Color("StickyInk")
    /// 레이저 포인터 주홍. 연결 안 됨 · 연결 실패 · 끝난 타이머.
    static let laser = Color("Laser")
    /// 연결됨 초록.
    static let live = Color("Live")
}
