import SwiftUI
import AppKit
import CoreImage.CIFilterBuiltins

/// 참가자 휴대폰에 남은 시간 띄우기 — 이 QR 을 찍으면 앱 없이(앱 클립) 남은 시간이 크게 뜬다. 무료.
/// 링크에는 '지금' 남은 시간이 실린다. 휴대폰은 혼자 세므로 멈추거나 시간을 바꾸면 다시 보여 준다 (→ Shared/ClipInvite.swift).
struct ParticipantQRView: View {
    let invite: ClipInvite

    init(entry: TimerEntry) {
        invite = ClipInvite(name: entry.displayName, remaining: entry.remaining, total: entry.targetSeconds,
                            isRunning: entry.isRunning)
    }

    var body: some View {
        VStack(spacing: 12) {
            Text(L("timer.share.title"))
                .font(.headline)
            if let qr = Self.qr(invite.url.absoluteString) {
                Image(nsImage: qr)
                    .interpolation(.none)
                    .resizable()
                    .frame(width: 220, height: 220)
                    .padding(10)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityHidden(true)
            }
            Text(L("timer.share.help"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(L("timer.share.copy")) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(invite.url.absoluteString, forType: .string)
            }
        }
        .padding(16)
        .frame(width: 280)
    }

    private static func qr(_ text: String) -> NSImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let image = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
              let cg = CIContext().createCGImage(image, from: image.extent) else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: image.extent.width, height: image.extent.height))
    }
}
