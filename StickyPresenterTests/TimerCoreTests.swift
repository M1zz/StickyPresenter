import XCTest

/// 타이머 입력 해석과 벽시계 틱 — `StickyPresenter/TimerCore.swift` 를 직접 컴파일해 검사한다.
final class TimerCoreTests: XCTestCase {

    // MARK: parseTimerInput

    func testPlainNumberIsMinutes() {
        XCTAssertEqual(parseTimerInput("10"), 600)
        XCTAssertEqual(parseTimerInput("  3 "), 180)
    }

    func testColonFormats() {
        XCTAssertEqual(parseTimerInput("5:30"), 330)
        XCTAssertEqual(parseTimerInput("1:15:00"), 4500)
    }

    func testUnitFormats() {
        XCTAssertEqual(parseTimerInput("1h 20m"), 4800)
        XCTAssertEqual(parseTimerInput("45s"), 45)
        XCTAssertEqual(parseTimerInput("2 hours"), 7200)
        XCTAssertEqual(parseTimerInput("10 mins"), 600)
        XCTAssertEqual(parseTimerInput("1 hr"), 3600)
        XCTAssertEqual(parseTimerInput("5 sec"), 5)
        XCTAssertEqual(parseTimerInput("1min 30sec"), 90)
    }

    func testUnreadableInputIsZero() {
        XCTAssertEqual(parseTimerInput(""), 0)
        XCTAssertEqual(parseTimerInput("abc"), 0)
        XCTAssertEqual(parseTimerInput("0"), 0)
        XCTAssertEqual(parseTimerInput("-5"), 0)
    }

    /// 긴 숫자를 치면 예전엔 미리보기의 Int 변환에서 앱이 죽었다.
    func testHugeInputIsRejectedInsteadOfOverflowing() {
        XCTAssertEqual(parseTimerInput("99999999999999999999"), 0)
        XCTAssertEqual(parseTimerInput("100h"), 0)
        XCTAssertEqual(parseTimerInput("99:59:59"), maxTimerSeconds)
    }

    func testShortTimeLabelNeverTraps() {
        XCTAssertEqual(shortTimeLabel(180), "3m")
        XCTAssertEqual(shortTimeLabel(90), "1:30")
        XCTAssertEqual(shortTimeLabel(4800), "1h 20m")
        XCTAssertEqual(shortTimeLabel(45), "45s")
        _ = shortTimeLabel(.greatestFiniteMagnitude)
        _ = shortTimeLabel(-10)
    }

    // MARK: parsePomodoroInput

    func testPomodoroInput() {
        XCTAssertEqual(parsePomodoroInput("25/5"), PomodoroConfig(focusSeconds: 1500, breakSeconds: 300))
        XCTAssertEqual(parsePomodoroInput("50m / 10m"), PomodoroConfig(focusSeconds: 3000, breakSeconds: 600))
        XCTAssertEqual(parsePomodoroInput("1:30/5"), PomodoroConfig(focusSeconds: 90, breakSeconds: 300))
        XCTAssertNil(parsePomodoroInput("25"))
        XCTAssertNil(parsePomodoroInput("25/"))
        XCTAssertNil(parsePomodoroInput("x/5"))
    }

    func testPomodoroLabel() {
        XCTAssertEqual(PomodoroConfig.classic.label, "25m/5m")
    }

    // MARK: TickClock

    func testTickClockCountsOnTimeTicks() {
        let start = Date(timeIntervalSinceReferenceDate: 1000)
        var clock = TickClock(start: start)
        XCTAssertEqual(clock.consume(now: start.addingTimeInterval(1.002)), 1)
        XCTAssertEqual(clock.consume(now: start.addingTimeInterval(2.004)), 1)
    }

    /// 발화가 늦게 오거나(메인 스레드 지연) 건너뛰어도 흐른 초를 잃지 않는다.
    func testTickClockCatchesUpAfterStall() {
        let start = Date(timeIntervalSinceReferenceDate: 1000)
        var clock = TickClock(start: start)
        XCTAssertEqual(clock.consume(now: start.addingTimeInterval(5.1)), 5)
        XCTAssertEqual(clock.consume(now: start.addingTimeInterval(6.0)), 1)
    }

    /// 조금 이른 발화(앵커와 타이머 예약 사이의 흔들림)에서도 한 틱을 빠뜨리지 않는다.
    func testTickClockAbsorbsJitterWithoutDrift() {
        let start = Date(timeIntervalSinceReferenceDate: 1000)
        var clock = TickClock(start: start)
        var total = 0
        for i in 1...600 {
            let jitter = (i % 2 == 0) ? -0.01 : 0.02
            total += clock.consume(now: start.addingTimeInterval(Double(i) + jitter))
        }
        XCTAssertEqual(total, 600)
    }

    func testTickClockIgnoresClockGoingBackwards() {
        let start = Date(timeIntervalSinceReferenceDate: 1000)
        var clock = TickClock(start: start)
        XCTAssertEqual(clock.consume(now: start.addingTimeInterval(-30)), 0)
        XCTAssertEqual(clock.anchor, start)
    }

    // MARK: Countdown (핵심 기능 timer)

    /// "0:10" 을 넣고 시작 → 1초마다 줄고, 끝 근처에서 붉어지고, 0 에서 끝난다.
    /// 시간은 벽시계(`TickClock`)에 날짜를 넣어 빠르게 흘린다 — 앱의 틱과 같은 셈이다.
    func testTenSecondCountdownRunsToTheEnd() {
        var countdown = Countdown(target: parseTimerInput("0:10"))
        XCTAssertEqual(countdown.target, 10)
        let start = Date(timeIntervalSinceReferenceDate: 5000)
        var clock = TickClock(start: start)

        for second in 1...10 {
            XCTAssertFalse(countdown.isFinished, "\(second - 1)초에 벌써 끝났다")
            countdown.advance(by: clock.consume(now: start.addingTimeInterval(Double(second))))
            XCTAssertEqual(countdown.remaining, TimeInterval(10 - second))
            if second < 10 { XCTAssertTrue(countdown.isWarning, "10초 타이머는 마지막 10초 내내 붉다") }
        }
        XCTAssertTrue(countdown.isFinished)
        XCTAssertFalse(countdown.isWarning, "끝나면 경고가 아니라 끝남 상태")

        // 끝난 뒤 시간이 더 흘러도 목표를 넘지 않는다.
        countdown.advance(by: clock.consume(now: start.addingTimeInterval(15)))
        XCTAssertEqual(countdown.elapsed, 10)
        XCTAssertEqual(countdown.remaining, 0)
    }

    /// 5분 타이머는 마지막 1분에야 붉어진다 — 처음부터 붉으면 경고가 아니다.
    func testWarningStartsNearTheEndOnly() {
        var countdown = Countdown(target: parseTimerInput("5"))
        XCTAssertFalse(countdown.isWarning)
        countdown.advance(by: 239)                // 남은 61초
        XCTAssertFalse(countdown.isWarning)
        countdown.advance(by: 1)                  // 남은 60초
        XCTAssertTrue(countdown.isWarning)
        countdown.advance(by: 60)
        XCTAssertTrue(countdown.isFinished)
        XCTAssertFalse(countdown.isWarning)
    }

    func testWarningThresholdsByLength() {
        XCTAssertEqual(Countdown.warningThreshold(for: 60), 10)
        XCTAssertEqual(Countdown.warningThreshold(for: 300), 60)
        XCTAssertEqual(Countdown.warningThreshold(for: 1200), 120)
        XCTAssertEqual(Countdown.warningThreshold(for: 2700), 180)
        XCTAssertEqual(Countdown.warningThreshold(for: 5400), 300)
    }

    /// Mac 이 잠들었다 깨도 흐른 시간만큼 줄고, 지나쳤으면 바로 끝난다.
    func testCountdownCatchesUpAfterSleep() {
        var countdown = Countdown(target: 600)
        let start = Date(timeIntervalSinceReferenceDate: 0)
        var clock = TickClock(start: start)
        countdown.advance(by: clock.consume(now: start.addingTimeInterval(200)))
        XCTAssertEqual(countdown.remaining, 400)
        countdown.advance(by: clock.consume(now: start.addingTimeInterval(1000)))
        XCTAssertTrue(countdown.isFinished)
        XCTAssertEqual(countdown.elapsed, 600)
    }

    // MARK: RemainingText (Siri "남은 시간?")

    func testRemainingTimeIsSpokenInWords() {
        let en = Locale(identifier: "en_US")
        XCTAssertEqual(RemainingText.spoken(750, locale: en), "12 minutes, 30 seconds")
        XCTAssertEqual(RemainingText.spoken(3_900, locale: en), "1 hour, 5 minutes")
        XCTAssertEqual(RemainingText.spoken(-5, locale: en), "0 seconds")   // 넘어간 시간은 0
    }
}
