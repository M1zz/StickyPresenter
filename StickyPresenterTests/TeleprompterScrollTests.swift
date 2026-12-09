import XCTest

/// 핵심 기능 teleprompter: 글이 고른 속도로 올라가고 대본 끝에서 저절로 멈춘다 (→ TeleprompterScroll.swift).
final class TeleprompterScrollTests: XCTestCase {

    /// 틱을 `seconds` 초 만큼 돌린다. 끝에 닿으면 앱처럼 그 자리에서 멈춘다.
    private func play(from offset: CGFloat = 0, speed: Double, seconds: Double,
                      maxOffset: CGFloat) -> (offset: CGFloat, stoppedAfterTicks: Int?) {
        var offset = offset
        for tick in 1...Int(seconds / TeleprompterScroll.tick) {
            offset = TeleprompterScroll.step(offset, speed: speed, maxOffset: maxOffset)
            if TeleprompterScroll.reachedEnd(offset, maxOffset: maxOffset) { return (offset, tick) }
        }
        return (offset, nil)
    }

    func testMovesAtTheChosenSpeed() {
        let slow = play(speed: 30, seconds: 2, maxOffset: 10_000)
        XCTAssertEqual(slow.offset, 60, accuracy: 0.01, "초당 30 이면 2초에 60")
        XCTAssertNil(slow.stoppedAfterTicks)

        let fast = play(speed: 90, seconds: 2, maxOffset: 10_000)
        XCTAssertEqual(fast.offset, 180, accuracy: 0.01, "세 배 빠르면 세 배 멀리")
    }

    /// 1초마다 같은 거리 — 중간에 빨라지거나 느려지지 않는다.
    func testSpeedIsEven() {
        var offset: CGFloat = 0
        var perSecond: [CGFloat] = []
        for _ in 0..<5 {
            let before = offset
            offset = play(from: offset, speed: 45, seconds: 1, maxOffset: 10_000).offset
            perSecond.append(offset - before)
        }
        for d in perSecond { XCTAssertEqual(d, 45, accuracy: 0.01) }
    }

    func testStopsByItselfAtTheEndOfTheScript() {
        // 대본 1000, 화면 500 → 마지막 줄이 화면 위 40% 에 닿는 800 이 끝.
        let end = TeleprompterScroll.maxOffset(content: 1000, viewport: 500)
        XCTAssertEqual(end, 800)

        let run = play(speed: 30, seconds: 120, maxOffset: end)
        XCTAssertEqual(run.offset, 800, "끝을 넘어가지 않는다")
        let ticks = try! XCTUnwrap(run.stoppedAfterTicks, "끝에서 저절로 멈춰야 한다")
        XCTAssertEqual(Double(ticks) * TeleprompterScroll.tick, 800.0 / 30.0, accuracy: 0.05,
                       "속도대로 가다 끝에 닿은 때 멈춘다")

        // 멈춘 자리에서 더 밀어도 그대로다.
        XCTAssertEqual(TeleprompterScroll.step(run.offset, speed: 120, maxOffset: end), 800)
    }

    /// 화면보다 짧은 대본은 올릴 것이 없다 — 바로 끝.
    func testShortScriptIsAlreadyAtTheEnd() {
        let end = TeleprompterScroll.maxOffset(content: 150, viewport: 500)
        XCTAssertEqual(end, 0)
        XCTAssertTrue(TeleprompterScroll.reachedEnd(0, maxOffset: end))
    }
}
