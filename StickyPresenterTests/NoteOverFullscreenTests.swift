import XCTest
import AppKit

/// 핵심 기능 note-over-fullscreen — 전체 화면 발표 위에 노트를 띄우고 글을 적는다.
/// 노트가 실제로 쓰는 창(`FloatingPanel.make`, → StickyPresenter/FloatingPanel.swift)을 만들어 검사한다.
final class NoteOverFullscreenTests: XCTestCase {
    private var panel: NSPanel!

    override func setUp() {
        _ = NSApplication.shared
        panel = FloatingPanel.make(frame: NSRect(x: 100, y: 100, width: 280, height: 220))
    }

    override func tearDown() {
        panel.close()
        panel = nil
    }

    /// 전체 화면 앱은 자기만의 Space 에 있다. 거기에 함께 들어가려면 두 가지가 다 있어야 한다.
    func testPanelJoinsTheFullScreenSpace() {
        XCTAssertTrue(panel.collectionBehavior.contains(.fullScreenAuxiliary),
                      "fullScreenAuxiliary 가 없으면 전체 화면 발표의 Space 에 노트가 들어가지 못한다")
        XCTAssertTrue(panel.collectionBehavior.contains(.canJoinAllSpaces),
                      "canJoinAllSpaces 가 없으면 발표가 전체 화면으로 넘어갈 때 노트가 원래 데스크탑에 남는다")
        XCTAssertFalse(panel.collectionBehavior.contains(.moveToActiveSpace))
    }

    /// 전체 화면 발표의 창(일반 레벨)보다 위에 그려진다.
    /// 참고: `isFloatingPanel = true` 가 레벨을 `.floating` 으로 되돌려, 지금 실제 레벨은 `.floating` 이다.
    func testPanelSitsAboveThePresentation() {
        XCTAssertGreaterThan(panel.level.rawValue, NSWindow.Level.normal.rawValue, "노트가 발표 창에 가려진다")
        XCTAssertGreaterThanOrEqual(panel.level.rawValue, NSWindow.Level.floating.rawValue)
    }

    /// 발표 중엔 Keynote 가 앞에 있다 — 이 앱이 비활성이어도 노트는 사라지지 않는다.
    func testPanelStaysWhileAnotherAppIsActive() {
        XCTAssertFalse(panel.hidesOnDeactivate, "다른 앱이 앞에 오면 노트가 숨는다")
        XCTAssertTrue(panel.isFloatingPanel)
    }

    /// 화면 공유에서 숨기기: 켜면 캡처에서 빠지고, 끄면 다시 보인다. 떠 있는 방식은 그대로다.
    func testPanelCanHideFromScreenSharing() {
        FloatingPanel.setHiddenFromSharing(true, on: panel)
        XCTAssertEqual(panel.sharingType, NSWindow.SharingType.none)
        XCTAssertTrue(panel.collectionBehavior.contains(.fullScreenAuxiliary))
        // xctest 안에서는 한 번 숨긴 창의 값이 되돌아오지 않는다(2026-12-23, macOS 27.0.1). 서명된 샌드박스 앱에서는
        // 떠 있는 창도 바로 돌아오는 것을 따로 확인했으므로, 여기서는 끌 때 고르는 값만 본다.
        XCTAssertEqual(FloatingPanel.sharingType(hidden: false), NSWindow.SharingType.readOnly)
    }

    /// 노트에 글을 적을 수 있어야 하고, 적는 동안 이 앱이 활성화돼 발표 Space 를 떠나게 하면 안 된다.
    func testPanelTakesTypingWithoutActivatingTheApp() {
        XCTAssertTrue(panel.canBecomeKey, "키 창이 될 수 없으면 노트에 글을 적을 수 없다")
        XCTAssertTrue(panel.styleMask.contains(.nonactivatingPanel),
                      "노트를 누를 때 앱이 활성화되면 전체 화면 발표에서 데스크탑으로 넘어간다")
        XCTAssertFalse(panel.ignoresMouseEvents, "노트를 눌러 커서를 둘 수 없다")

        let text = NSTextView(frame: panel.contentLayoutRect)
        panel.contentView = text
        XCTAssertTrue(panel.makeFirstResponder(text), "노트 안의 글 칸이 입력을 받지 못한다")
        text.insertText("다음 장: 예산", replacementRange: NSRange(location: 0, length: 0))
        XCTAssertEqual(text.string, "다음 장: 예산")
    }
}
