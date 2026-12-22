//
//  StickyPresenterClipApp.swift
//  StickyPresenterClip
//
//  진행자가 보낸 링크(QR)를 열면 앱 없이 남은 시간이 크게 뜬다 (→ ClipCountdownView · Shared/ClipInvite.swift).
//

import StoreKit
import SwiftUI

@main
struct StickyPresenterClipApp: App {
    @State private var invite: ClipInvite?
    @State private var showsStore = false

    var body: some Scene {
        WindowGroup {
            Group {
                if let invite {
                    ClipCountdownView(invite: invite)
                } else {
                    empty
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button { showsStore = true } label: {
                    Label("앱 받기", systemImage: "arrow.down.circle").fontWeight(.semibold).frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .padding(.horizontal, 24)
                .padding(.bottom, 8)
            }
            .appStoreOverlay(isPresented: $showsStore) { SKOverlay.AppClipConfiguration(position: .bottom) }
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { open($0.webpageURL) }
            .onOpenURL { open($0) }
            #if DEBUG
            // 시뮬레이터 확인용: simctl 로 띄우면 링크가 활동으로 오지 않아 환경 변수에서 읽는다.
            .task { if invite == nil { open(ProcessInfo.processInfo.environment["_XCAppClipURL"].flatMap(URL.init(string:))) } }
            #endif
        }
    }

    private var empty: some View {
        VStack(spacing: 16) {
            Image(systemName: "timer").font(.system(size: 64)).foregroundStyle(.tint)
            Text("진행자가 보낸 타이머 링크를 열면 남은 시간이 크게 보여요.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func open(_ url: URL?) {
        guard let found = ClipInvite(url: url) else { return }
        invite = found
        found.keepForApp()
    }
}
