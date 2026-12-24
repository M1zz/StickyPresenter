import SwiftUI
import LeeoKit

// MARK: - 설정
// 리모컨 화면 왼쪽 위 톱니바퀴에서 연다. 앱 자체에는 바꿀 설정이 거의 없어서
// 도움말 · 의견 보내기를 모아 두는 자리다.

struct RemoteSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var pro = RemotePro.shared
    @State private var showsPaywall = false
    @State private var showsGraduation = false
    @State private var showsManage = false
    let onShowIntro: () -> Void

    var body: some View {
        NavigationStack {
            List {
                // 응원 부탁은 이미 Pro 를 가진 사람에게만, 리모컨을 자주 연 뒤 드물게 — 발표 중 화면이 아니라 설정에서.
                if pro.hasPro {
                    LeeoTipAskSlot<RemoteSpec>(tipJar: RemoteSpec.tipJar, reached: RemoteTipMoments.reachedNow)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                proSection

                Section("도움말") {
                    Button {
                        dismiss()
                        onShowIntro()
                    } label: {
                        Label("처음 안내 다시 보기", systemImage: "sparkles")
                    }
                    Link(destination: RemoteSpec.macAppURL) {
                        Label("Mac 앱 받기", systemImage: "arrow.down.app")
                    }
                    NavigationLink(LeeoRoadmapText.entry) { LeeoRoadmapView<RemoteSpec>() }
                }

                Section {
                    LeeoSupportSection<RemoteSpec>()
                }
            }
            .sheet(isPresented: $showsPaywall) { RemotePaywallView() }
            .sheet(isPresented: $showsGraduation) {
                // 졸업가가 아직 스토어에 없으면 평생을 그대로 판다.
                LeeoGraduationOfferView(graduate: pro.product(RemoteProducts.graduate)
                                                  ?? pro.product(RemoteProducts.lifetime)) {
                    await pro.didPurchase()
                }
            }
            .manageSubscriptionsSheet(isPresented: $showsManage)
            .navigationTitle("설정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Label("완료", systemImage: "checkmark") }
                }
            }
        }
    }

    // MARK: 요금제와 응원

    @ViewBuilder
    private var proSection: some View {
        Section {
            if pro.hasPro {
                // 산 사람은 눌러서 내 회원 카드로 들어간다
                LeeoPlanLink<RemoteSpec>(.remotePro) {
                    Label("Pro 사용 중", systemImage: "checkmark.seal.fill")
                } plans: {
                    RemotePaywallView()
                }
                if pro.subscription != nil {
                    Button(LeeoLadderText.manageSubscription) { showsManage = true }
                    // 구독 중이면 언제든 평생으로 옮겨 갈 길을 둔다.
                    Button(LeeoLadderText.switchToLifetimeEntry) { showsGraduation = true }
                }
            } else {
                Button { showsPaywall = true } label: {
                    Label("Pro 둘러보기", systemImage: "sparkles")
                }
            }
            // 판매 중인 팁이 있어야 선다
            LeeoTipJarLink<RemoteSpec>(tipJar: RemoteSpec.tipJar)
            if let first = pro.store.gifts.first, let last = pro.store.gifts.last {
                RemoteGiftRow(first: first, last: last, gifts: pro.store.gifts)
            }
            if !pro.hasPro {
                Button("구매 복원") { Task { await pro.store.restore(); await pro.didPurchase() } }
                    .disabled(pro.store.isRestoring)
            }
        } header: {
            Text(LeeoTipText.planSection)
        }
    }
}

// MARK: - 선물하기

/// 요금제 칸의 '선물하기' 줄 — Pro 평생 · 1개월 · 1년 중 골라 보낸다(LeeoKit `LeeoGiftPickerView`).
/// 상품이 App Store 에서 와야 선다. 적힌 순서대로 불러오므로 마지막이 오면 다 온 것이다.
private struct RemoteGiftRow: View {
    @ObservedObject var first: LeeoGiftStore
    @ObservedObject var last: LeeoGiftStore
    let gifts: [LeeoGiftStore]
    @State private var showSupport = false

    var body: some View {
        let senders = gifts.filter { $0.isAvailable || $0.pendingCount > 0 || !$0.sentGifts.isEmpty }
        if !senders.isEmpty {
            NavigationLink {
                LeeoGiftPickerView<RemoteSpec>(gifts: senders, showsRedeemLink: false,
                                               onContactSupport: { showSupport = true })
                    .sheet(isPresented: $showSupport) {
                        NavigationStack {
                            LeeoFeedbackView<RemoteSpec>(initialType: .bug,
                                                         extraInfo: gifts.flatMap(\.supportLines),
                                                         initialCategory: .purchase)
                        }
                    }
            } label: {
                Label(LeeoGiftText.sendEntry, systemImage: "gift.fill")
            }
        }
    }
}

// MARK: - 응원 부탁 순간

/// 팁을 부탁할 순간 — 리모컨을 연 횟수(`LeeoEngagement` 가 센다). 큰 것부터.
enum RemoteTipMoments {
    static let launches = [100, 30, 10]

    static func reached(launches count: Int) -> [LeeoTipMoment] {
        launches.filter { count >= $0 }.map {
            LeeoTipMoment(id: "launches.\($0)", message: String(localized: "리모컨을 \($0)번 열었어요"))
        }
    }

    static var reachedNow: [LeeoTipMoment] { reached(launches: LeeoEngagement.shared.launchCount) }
}
