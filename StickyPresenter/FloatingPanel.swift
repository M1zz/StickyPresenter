import AppKit

// MARK: - Floating Panel
//
// 노트 · 텔레프롬프터가 뜨는 창. 전체 화면으로 재생 중인 발표(Keynote 등) 위에 떠 있어야 하고,
// 그 위에서 글을 적어도 발표 앱이 뒤로 밀리지 않아야 한다.
// 테스트(NoteOverFullscreenTests)가 이 함수로 만든 창을 직접 검사한다 — 창 모양은 여기 한 곳에서만 정한다.

enum FloatingPanel {
    static func make(frame: NSRect) -> NSPanel {
        let panel = NSPanel(
            contentRect: frame,
            styleMask: [.nonactivatingPanel, .titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        // 높이는 .floating(일반 창 바로 위) — 전체 화면 발표 위에 뜨는 것은 fullScreenAuxiliary 가 맡는다.
        // (예전 '.maximumWindow' 줄은 이 줄이 곧바로 덮어써서 쓰이지 않았다 — 2026-12-11 지움, 동작 그대로)
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.standardWindowButton(.closeButton)?.isHidden = true
        panel.standardWindowButton(.miniaturizeButton)?.isHidden = true
        panel.standardWindowButton(.zoomButton)?.isHidden = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.worksWhenModal = true
        panel.isReleasedWhenClosed = false  // Swift ARC와 충돌 방지 (이중 해제 크래시)
        return panel
    }

    /// 화면 공유 · 녹화 · 캡처에서 이 창만 빼 준다. 이 맥 화면에는 그대로 보인다.
    /// 2026-12-23 macOS 27.0.1 에서 ScreenCaptureKit 실시간 스트림 · 한 장 캡처 · screencapture 셋 다 빠지는 것을 확인했다.
    /// ⚠️ macOS 15.4 ~ 26 에서는 그대로 찍힌다는 보고가 있어, 버튼 설명에 미리 확인하라고 적는다(teleprompter.hide).
    static func setHiddenFromSharing(_ hidden: Bool, on panel: NSPanel) {
        panel.sharingType = sharingType(hidden: hidden)
    }

    static func sharingType(hidden: Bool) -> NSWindow.SharingType { hidden ? .none : .readOnly }
}
