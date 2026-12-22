import XCTest

/// 참가자 휴대폰에 남은 시간 띄우기 — 링크가 시간을 그대로 싣고, 이상한 링크는 버린다 (→ Shared/ClipInvite.swift).
final class ClipInviteTests: XCTestCase {

    /// 돌고 있는 타이머: 끝나는 시각이 링크를 거쳐 그대로 돌아오고, 그 시각까지 혼자 센다.
    func testRunningTimerRoundTrip() throws {
        let now = Date(timeIntervalSince1970: Date().timeIntervalSince1970.rounded())
        let sent = ClipInvite(name: "토론 · 2부", remaining: 300, total: 600, isRunning: true, now: now)
        XCTAssertEqual(sent.url.host, "appclip.apple.com")
        let received = try XCTUnwrap(ClipInvite(url: sent.url))
        XCTAssertEqual(received, sent)
        XCTAssertTrue(received.isRunning)
        XCTAssertEqual(received.remaining(at: now), 300, accuracy: 1)
        XCTAssertEqual(received.remaining(at: now.addingTimeInterval(120)), 180, accuracy: 1)
        XCTAssertEqual(received.remaining(at: now.addingTimeInterval(900)), 0)
        XCTAssertEqual(received.progress(at: now), 0.5, accuracy: 0.01)
    }

    /// 멈춘 타이머: 남은 시간이 그대로 멈춰 있다.
    func testPausedTimerStaysPut() throws {
        let sent = ClipInvite(name: "", remaining: 90, total: 180, isRunning: false)
        let received = try XCTUnwrap(ClipInvite(url: sent.url))
        XCTAssertFalse(received.isRunning)
        XCTAssertEqual(received.remaining(at: Date().addingTimeInterval(3600)), 90)
    }

    /// 남의 주소 · 없는 길이 · 너무 먼 끝 시각 · 전체보다 큰 남은 시간은 버리고, 긴 이름은 자른다.
    func testRejectsOddLinks() {
        let base = "https://appclip.apple.com/id?p=com.leeo.StickyPresenter.Clip"
        XCTAssertNil(ClipInvite(url: URL(string: "https://example.com/id?t=60&r=30")))
        XCTAssertNil(ClipInvite(url: URL(string: base + "&r=30")))
        XCTAssertNil(ClipInvite(url: URL(string: base + "&t=0&r=0")))
        XCTAssertNil(ClipInvite(url: URL(string: base + "&t=999999&r=1")))
        XCTAssertNil(ClipInvite(url: URL(string: base + "&t=60&r=90")))
        XCTAssertNil(ClipInvite(url: URL(string: base + "&t=60&e=99999999999")))
        XCTAssertNil(ClipInvite(url: URL(string: base + "&t=60&e=12")))
        let long = ClipInvite(url: URL(string: base + "&t=60&r=30&n=" + String(repeating: "a", count: 200)))
        XCTAssertEqual(long?.name.count, 40)
    }
}
