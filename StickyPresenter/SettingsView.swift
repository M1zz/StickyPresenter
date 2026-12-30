import SwiftUI
import AppKit
import ServiceManagement
import LeeoKit

// MARK: - Settings
// 메뉴 막대 ▸ 설정… (⌘,) 에서 여는 창.
//
// 예전에는 SwiftUI `Settings` 장면에 지원 섹션만 있었는데, 이 앱은 Dock 도 앱 메뉴도 없는
// 메뉴 막대 앱이라 그 창을 여는 길이 아예 없었다. 창은 AppDelegate 가 직접 띄운다.

struct SettingsView: View {
    @ObservedObject private var notes = NoteManager.shared
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var launchError: String?
    @State private var showRoadmap = false
    @ObservedObject private var purchases = Purchases.shared
    @AppStorage(TimerListManager.autoCloseKey) private var closesFinishedTimers = false
    let onShowGuide: () -> Void

    var body: some View {
        Form {
            // 요금제 · 응원 · 선물을 맨 위 한 칸에. 복원은 칸 끝에.
            Section {
                PlanSettingsRows()
                MemberCardRow()
                TipJarRow()
                if let first = Purchases.shared.store.gifts.first, let last = Purchases.shared.store.gifts.last {
                    GiftRow(first: first, last: last, gifts: Purchases.shared.store.gifts)
                }
                RestorePurchasesRow()
            } header: {
                Text(LeeoTipText.planSection)
            }

            Section(L("settings.general")) {
                Toggle(L("settings.launchAtLogin"), isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, on in setLaunchAtLogin(on) }
                    .leeoShake(trigger: launchError, when: launchError != nil)
                if let launchError {
                    Text(launchError)
                        .font(.system(size: 11))
                        .foregroundStyle(.red)
                }
                Picker(L("settings.defaultColor"), selection: $notes.defaultColor) {
                    ForEach(NoteColor.allCases, id: \.self) { color in
                        Text(color.localizedName).tag(color)
                    }
                }
                // Pro. 무료로 켜려 하면 페이월이 뜨고 스위치는 꺼진 채로 남는다.
                Toggle(L("plan.table.autoClose"), isOn: Binding(
                    get: { closesFinishedTimers && purchases.allows(.autoClose) },
                    set: { closesFinishedTimers = $0 && Gate.open(.autoClose) }
                ))
            }

            // 노트를 파일로 — 기본 내보내기라 칸과 상관없이 열려 있다.
            Section(L("settings.notes")) {
                Button(L("settings.exportNotes")) { notes.exportNotes() }
                    .disabled(notes.notes.isEmpty)
                Button(L("settings.importNotes")) { notes.importNotes() }
            }

            Section(L("settings.help")) {
                Button(L("settings.showGuide"), action: onShowGuide)
                Button(L("settings.revealNotes")) {
                    NSWorkspace.shared.activateFileViewerSelecting([NoteFileStore.default.fileURL])
                }
                .help(L("settings.revealNotes.help"))
            }

            Section {
                LeeoSupportSection<StickyPresenterSpec>()
                // 앞으로 만들 기능 — 원본은 StickyPresenterRoadmap.swift
                Button(LeeoRoadmapText.entry) { showRoadmap = true }
                // 친구에게 소개하기 — App Store ID 가 없으면 그리지 않는다
                LeeoShareAppLink<StickyPresenterSpec>()
            } header: {
                Text(L("settings.support"))
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .frame(minHeight: 460)
        .leeoDepth(showRoadmap)
        .sheet(isPresented: $showRoadmap) { RoadmapScreen() }
    }

    /// 로그인 항목 등록. 실패하면 토글을 실제 상태로 되돌리고 이유를 보여 준다 —
    /// 켜진 것처럼 보이는데 다음 로그인에 안 켜지면 사용자는 알 방법이 없다.
    private func setLaunchAtLogin(_ on: Bool) {
        let service = SMAppService.mainApp
        do {
            if on, service.status != .enabled {
                try service.register()
            } else if !on, service.status == .enabled {
                try service.unregister()
            }
            launchError = nil
        } catch {
            launchError = L("settings.launchAtLogin.failed", error.localizedDescription)
        }
        let actual = service.status == .enabled
        if actual != launchAtLogin { launchAtLogin = actual }
        if service.status == .requiresApproval {
            launchError = L("settings.launchAtLogin.approval")
            SMAppService.openSystemSettingsLoginItems()
        }
    }
}

// MARK: - Plus · Pro

/// 지금 쓰는 칸 · 요금제 보기 · 평생으로 바꾸기 · 구독 관리.
private struct PlanSettingsRows: View {
    @ObservedObject private var purchases = Purchases.shared
    @Environment(\.openURL) private var openURL

    var body: some View {
        LabeledContent(L("plan.current"), value: purchases.tier.title)
        if purchases.isEarlyUser {
            Text(L("plan.settings.earlyUser"))
                .foregroundStyle(.secondary)
        }
        if purchases.tier < .pro {
            Button(L("plan.settings.seePlans")) { Paywall.present() }
        }
        // 구독 중이면 졸업가, 아니면 평생을 고른 페이월. 이미 평생 Pro 면 바꿀 것이 없다.
        if !purchases.ownsLifetime(.pro), !purchases.isEarlyUser {
            Button(LeeoLadderText.switchToLifetimeEntry) { Paywall.presentGraduation() }
        }
        if purchases.subscription != nil, let url = URL(string: "https://apps.apple.com/account/subscriptions") {
            Button(LeeoLadderText.manageSubscription) { openURL(url) }
        }
    }
}

/// 구매 복원. 요금제 칸 맨 끝(응원 · 선물 아래)에 선다.
private struct RestorePurchasesRow: View {
    @ObservedObject private var purchases = Purchases.shared
    /// 구매 복원을 누른 뒤에만 보이는 한 줄.
    @State private var restoreMessage: String?

    var body: some View {
        Button(L("plan.restore")) {
            Task {
                await purchases.restore()
                restoreMessage = purchases.failureMessage
            }
        }
        .disabled(purchases.isWorking)
        .leeoShake(trigger: restoreMessage, when: restoreMessage != nil)
        if let restoreMessage {
            Text(restoreMessage)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - 내 회원 카드

/// 설정의 '내 회원 카드' 줄. 요금제를 구독하거나 산 사람에게만 선다.
/// 설정 창에는 내비게이션이 없어 `LeeoMemberCardRow` 대신 시트로 연다(응원하기와 같다).
private struct MemberCardRow: View {
    @ObservedObject private var purchases = Purchases.shared
    @State private var showCard = false

    var body: some View {
        if let plan = purchases.tier.plan {
            Button {
                showCard = true
            } label: {
                LabeledContent(plan.name, value: LeeoMemberCardText.entry)
            }
            .buttonStyle(.plain)
            .sheet(isPresented: $showCard) {
                NavigationStack {
                    LeeoMemberCardView<StickyPresenterSpec>(plan) { PlansSheet() }
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button(L("Close")) { showCard = false }
                            }
                        }
                }
                .frame(minWidth: 420, minHeight: 560)
            }
        }
    }
}

// MARK: - 응원하기 (팁)

/// 설정의 '개발자 응원하기' 줄. 판매 중인 팁이 있어야 선다.
/// 설정 창에는 내비게이션이 없어 `LeeoTipJarLink` 대신 시트로 연다(앞으로 만들 기능과 같다).
private struct TipJarRow: View {
    @ObservedObject private var tipJar = StickyPresenterSpec.tipJar
    @State private var showTipJar = false

    var body: some View {
        if tipJar.isAvailable {
            Button(LeeoTipText.entry) { showTipJar = true }
                .sheet(isPresented: $showTipJar) {
                    NavigationStack {
                        LeeoTipJarView<StickyPresenterSpec>(tipJar: tipJar)
                            .toolbar {
                                ToolbarItem(placement: .cancellationAction) {
                                    Button(L("Close")) { showTipJar = false }
                                }
                            }
                    }
                    .frame(minWidth: 420, minHeight: 480)
                }
        }
    }
}

// MARK: - 선물하기

/// 설정의 '선물하기' 줄. 칸 · 기간(Plus · Pro 1개월 · 1년)을 고르고 선물하는 한 화면을 시트로 연다(LeeoKit `LeeoGiftPickerView`).
/// 설정 창에는 내비게이션이 없어 응원하기처럼 시트로 연다.
/// ⚠️ 상품이 App Store 에서 와야 줄이 선다(`isAvailable`). 이미 보냈거나 결제만 되고 코드를 못 받은 선물이 있으면 늘 선다.
/// ⚠️ 선물 엔진은 따로 지켜본다 — 상품은 앱이 뜬 뒤에 온다. 적힌 순서대로 불러오므로 마지막이 오면 다 온 것이다.
private struct GiftRow: View {
    @ObservedObject var first: LeeoGiftStore
    @ObservedObject var last: LeeoGiftStore
    let gifts: [LeeoGiftStore]
    @State private var showGift = false
    @State private var showSupport = false

    private var senders: [LeeoGiftStore] {
        gifts.filter { $0.isAvailable || $0.pendingCount > 0 || !$0.sentGifts.isEmpty }
    }

    var body: some View {
        let senders = self.senders
        if !senders.isEmpty {
            Button(L("settings.gift")) { showGift = true }
                .sheet(isPresented: $showGift) {
                    NavigationStack {
                        LeeoGiftPickerView<StickyPresenterSpec>(gifts: senders, showsRedeemLink: false,
                                                                onContactSupport: { showSupport = true })
                            .toolbar {
                                ToolbarItem(placement: .cancellationAction) {
                                    Button(L("Close")) { showGift = false }
                                }
                            }
                            .sheet(isPresented: $showSupport) {
                                NavigationStack {
                                    LeeoFeedbackView<StickyPresenterSpec>(initialType: .bug,
                                                                          extraInfo: gifts.flatMap(\.supportLines),
                                                                          initialCategory: .purchase)
                                }
                                .frame(minWidth: 420, minHeight: 480)
                            }
                    }
                    .frame(minWidth: 420, minHeight: 520)
                }
        }
    }
}
