import XCTest

/// 핵심 기능 remote — iPhone 리모컨이 4자리 코드로 붙어 Mac 의 타이머를 시작하고 멈춘다.
/// 네트워크 없이 Mac 이 쓰는 판단(→ StickyPresenter/RemoteCore.swift)과 규약(→ Shared/RemoteProtocol.swift)을 검사한다.
final class RemoteCoreTests: XCTestCase {

    // MARK: 페어링 (4자리 코드)

    private let code = "0427"

    private func invite(_ request: PairingRequest?, paired: Set<String> = []) throws -> InvitationVerdict {
        let context = try request.map { try $0.encoded() }
        return InvitationVerdict.judge(context: context, pairingCode: code) { paired.contains($0) }
    }

    func testRightCodeIsAcceptedAndRemembered() throws {
        let verdict = try invite(PairingRequest(remoteID: "phone-A", remoteName: "A의 iPhone", code: "0427"))
        XCTAssertTrue(verdict.accepts)
        guard case .codeMatched(let request) = verdict else { return XCTFail("코드가 맞았는데 \(verdict)") }
        XCTAssertEqual(request.remoteID, "phone-A", "기억해 둘 리모컨이 다르다")
    }

    func testWrongCodeIsRejected() throws {
        for wrong in ["0428", "427", "04270", ""] {
            let verdict = try invite(PairingRequest(remoteID: "phone-B", remoteName: "B의 iPhone", code: wrong))
            XCTAssertFalse(verdict.accepts, "틀린 코드 \(wrong) 로 붙었다")
            guard case .wrongCode(let request) = verdict else { return XCTFail("\(verdict)") }
            XCTAssertEqual(request.remoteName, "B의 iPhone", "메뉴에 보여 줄 기기 이름을 잃었다")
        }
    }

    func testNewRemoteWithoutCodeIsRejected() throws {
        let verdict = try invite(PairingRequest(remoteID: "phone-C", remoteName: "C", code: nil))
        XCTAssertFalse(verdict.accepts, "처음 온 리모컨이 코드 없이 붙었다")
    }

    func testPairedRemoteNeedsNoCode() throws {
        let noCode = try invite(PairingRequest(remoteID: "phone-A", remoteName: "A", code: nil), paired: ["phone-A"])
        XCTAssertTrue(noCode.accepts, "한 번 통과한 리모컨이 코드를 또 요구받는다")
        guard case .paired = noCode else { return XCTFail("\(noCode)") }

        // 코드가 바뀐 뒤 옛 코드를 실어 와도 아는 리모컨은 받는다.
        let staleCode = try invite(PairingRequest(remoteID: "phone-A", remoteName: "A", code: "9999"), paired: ["phone-A"])
        XCTAssertTrue(staleCode.accepts)

        // 다른 리모컨은 그 짝을 빌려 쓰지 못한다.
        let stranger = try invite(PairingRequest(remoteID: "phone-Z", remoteName: "Z", code: nil), paired: ["phone-A"])
        XCTAssertFalse(stranger.accepts)
    }

    func testInvitationWithoutIdentityIsRejected() throws {
        guard case .outdated = try invite(nil) else { return XCTFail("신원 없는 초대를 받았다") }
        let garbage = InvitationVerdict.judge(context: Data("hello".utf8), pairingCode: code) { _ in true }
        XCTAssertFalse(garbage.accepts, "읽을 수 없는 초대를 받았다")
    }

    // MARK: 명령 → 타이머

    /// 리모컨이 보낸 그대로 바이트로 만들어 Mac 이 받는 길로 넣는다.
    private func send(_ command: RemoteCommand, to timers: [ClockTimer]) throws -> Bool {
        let data = try RemotePacket.command(command).encoded()
        guard let received = RemoteInbox.command(from: data) else {
            XCTFail("Mac 이 리모컨 명령을 읽지 못했다"); return false
        }
        guard case .toggleRun(let id) = received else {
            XCTFail("보낸 명령과 받은 명령이 다르다: \(received)"); return false
        }
        return RemoteInbox.toggleRun(id, among: timers)
    }

    func testToggleRunStartsAndStopsTheTimer() throws {
        let other = ClockTimer(target: 300)
        let timer = ClockTimer(target: 600)
        let timers = [other, timer]

        XCTAssertTrue(try send(.toggleRun(timer.id), to: timers))
        XCTAssertTrue(timer.isRunning, "iPhone 에서 눌렀는데 타이머가 시작하지 않았다")
        timer.pass(30)
        XCTAssertEqual(timer.countdown.remaining, 570)

        XCTAssertTrue(try send(.toggleRun(timer.id), to: timers))
        XCTAssertFalse(timer.isRunning, "iPhone 에서 다시 눌렀는데 멈추지 않았다")
        timer.pass(30)
        XCTAssertEqual(timer.countdown.remaining, 570, "멈춘 타이머의 시간이 줄었다")

        XCTAssertFalse(other.isRunning, "다른 타이머까지 움직였다")
    }

    func testToggleRunOnFinishedTimerRestartsFromTheTop() throws {
        let timer = ClockTimer(target: 10)
        XCTAssertTrue(try send(.toggleRun(timer.id), to: [timer]))
        timer.pass(10)
        XCTAssertTrue(timer.isFinished)

        XCTAssertTrue(try send(.toggleRun(timer.id), to: [timer]))
        XCTAssertTrue(timer.isRunning)
        XCTAssertEqual(timer.countdown.remaining, 10, "끝난 타이머를 다시 누르면 처음부터 시작해야 한다")
    }

    func testToggleRunForUnknownTimerDoesNothing() throws {
        let timer = ClockTimer(target: 60)
        XCTAssertFalse(try send(.toggleRun(UUID()), to: [timer]))
        XCTAssertFalse(timer.isRunning)
    }

    func testStatePacketIsNotTakenAsCommand() throws {
        let state = try RemotePacket.state(RemoteState(hostName: "Mac", timers: [])).encoded()
        XCTAssertNil(RemoteInbox.command(from: state))
        XCTAssertNil(RemoteInbox.command(from: Data("{}".utf8)))
    }
}

/// `TimerEntry` 처럼 돌고 멈추는 타이머 — 시간 셈은 앱과 같은 `Countdown` 이 한다.
private final class ClockTimer: RemoteDrivenTimer {
    let id = UUID()
    private(set) var countdown: Countdown
    private(set) var isRunning = false

    init(target: TimeInterval) { countdown = Countdown(target: target) }

    var isFinished: Bool { countdown.isFinished }
    func toggleRunning() { isRunning.toggle() }
    func reset() { isRunning = false; countdown = Countdown(target: countdown.target) }

    /// 시간이 흐른다. 도는 중일 때만 줄고, 끝나면 멈춘다.
    func pass(_ seconds: Int) {
        guard isRunning else { return }
        countdown.advance(by: seconds)
        if countdown.isFinished { isRunning = false }
    }
}
