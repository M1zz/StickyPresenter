import Foundation

// MARK: - 리모컨 판단 (Mac 쪽)
//
// 누구를 받을지, 들어온 바이트가 무슨 명령인지, 재생 버튼이 타이머에 무엇을 하는지.
// MultipeerConnectivity · 창 · 싱글턴 없이 부를 수 있어서 테스트(RemoteCoreTests)가
// 이 파일과 Shared/RemoteProtocol.swift 를 직접 컴파일해 검사한다. 연결은 RemoteControlHost 가 맡는다.

/// 들어온 초대 하나에 대한 판정. 규약은 `PairingRequest` 참고.
enum InvitationVerdict {
    /// 신원이 없거나 읽을 수 없다 — 페어링을 모르는 옛 리모컨 앱.
    case outdated
    /// 전에 코드를 맞춘 리모컨 — 코드 없이 받는다.
    case paired(PairingRequest)
    /// 처음 온 리모컨이 코드를 맞췄다 — 받고 기억해 둔다.
    case codeMatched(PairingRequest)
    /// 처음 온 리모컨인데 코드가 틀렸거나 없다.
    case wrongCode(PairingRequest)

    static func judge(context: Data?, pairingCode: String,
                      isPaired: (_ remoteID: String) -> Bool) -> InvitationVerdict {
        guard let context, let request = try? PairingRequest.decode(context) else { return .outdated }
        if isPaired(request.remoteID) { return .paired(request) }
        return request.code == pairingCode ? .codeMatched(request) : .wrongCode(request)
    }

    var accepts: Bool {
        switch self {
        case .paired, .codeMatched: return true
        case .outdated, .wrongCode: return false
        }
    }
}

/// 리모컨의 재생 버튼이 닿는 타이머. Mac 의 `TimerEntry` 가 따른다.
protocol RemoteDrivenTimer: AnyObject {
    var id: UUID { get }
    var isFinished: Bool { get }
    func toggleRunning()
    func reset()
}

enum RemoteInbox {
    /// 받은 바이트에서 명령을 꺼낸다. 깨졌거나 명령이 아니면 nil — 리모컨이 상태를 보내오는 일은 없다.
    static func command(from data: Data) -> RemoteCommand? {
        guard let packet = try? RemotePacket.decode(data), case .command(let command) = packet else { return nil }
        return command
    }

    /// 재생/일시정지. 완료된 타이머를 다시 누르면 되감고 시작 — 패널의 재생 버튼과 같은 동작.
    /// 그 타이머가 없으면 false.
    @discardableResult
    static func toggleRun(_ id: UUID, among timers: [some RemoteDrivenTimer]) -> Bool {
        guard let timer = timers.first(where: { $0.id == id }) else { return false }
        if timer.isFinished { timer.reset() }
        timer.toggleRunning()
        return true
    }
}
