import SwiftUI

/// 참가자 휴대폰의 남은 시간 — 크게, 한 화면에. 앱 클립과 리모컨 앱이 같이 쓴다 (→ Shared/ClipInvite.swift).
/// 링크에 실린 '끝나는 시각'으로 혼자 센다. Mac 의 일시정지 · 시간 바꾸기는 따라가지 못한다.
struct ClipCountdownView: View {
    let invite: ClipInvite

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = invite.remaining(at: context.date)
            VStack(spacing: 16) {
                Spacer(minLength: 0)
                if !invite.name.isEmpty {
                    Text(invite.name)
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                }
                Text(Self.format(left))
                    .font(.system(size: 160, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.3)
                    .foregroundStyle(left <= 0 ? Color("Laser") : Color.primary)
                    .contentTransition(.numericText(countsDown: true))
                    .accessibilityLabel("남은 시간")
                    .accessibilityValue(Duration.seconds(Int(left.rounded(.up)))
                        .formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide)))
                ProgressView(value: invite.progress(at: context.date))
                    .tint(left <= 0 ? Color("Laser") : .accentColor)
                    .scaleEffect(y: 2)
                if left <= 0 {
                    badge("끝났어요", systemImage: "flag.checkered")
                } else if !invite.isRunning {
                    badge("일시정지됨", systemImage: "pause.fill")
                }
                Spacer(minLength: 0)
                Text("링크를 받은 때부터 혼자 세요. 진행자가 멈추거나 시간을 바꾸면 새 링크를 받아 주세요.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        // 보는 동안 화면이 꺼지지 않게.
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    private func badge(_ title: LocalizedStringKey, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.headline)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Capsule().fill(Color.accentColor.opacity(0.2)))
    }

    static func format(_ t: TimeInterval) -> String {
        let total = Int(t.rounded(.up))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
    }
}
