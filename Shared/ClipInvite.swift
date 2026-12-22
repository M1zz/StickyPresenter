import Foundation

// MARK: - 참가자 휴대폰에 남은 시간 띄우기 (앱 클립 링크)
//
// 링크 하나로 앱 없이 참가자 휴대폰에 남은 시간이 크게 뜬다. 링크는 Apple 이 앱 클립마다 주는 기본 주소다.
// 앱 클립은 Bonjour · Multipeer 를 쓸 수 없어서 Mac 에 붙지 못한다. 그래서 링크에 '언제 끝나는지'를 싣고
// 휴대폰이 혼자 센다 — 진행자가 멈추거나 시간을 바꾸면 따라가지 못하니 새 링크(QR)를 다시 보여 준다.
// Mac 앱 · 리모컨 · 앱 클립(StickyPresenterRemote/project.yml)이 이 파일 하나를 함께 컴파일한다.

struct ClipInvite: Equatable {
    /// 지금 구간 — 타이머 이름이나 뽀모도로 구간("집중 · #2").
    var name: String
    /// 구간 전체 길이(초).
    var total: Int
    /// 돌고 있으면 끝나는 시각. nil 이면 멈춰 있다.
    var endsAt: Date?
    /// 멈춰 있을 때 남은 초.
    var pausedRemaining: Int

    static let maxSeconds = 24 * 3600
    private static let base = "https://appclip.apple.com/id?p=com.leeo.StickyPresenter.Clip"

    init(name: String, total: Int, endsAt: Date?, pausedRemaining: Int = 0) {
        self.name = Self.clean(name)
        self.total = min(max(1, total), Self.maxSeconds)
        self.endsAt = endsAt.map { Date(timeIntervalSince1970: $0.timeIntervalSince1970.rounded()) }
        self.pausedRemaining = min(max(0, pausedRemaining), self.total)
    }

    /// 남은 시간 · 전체 · 돌고 있는가로 — Mac 의 타이머와 리모컨이 받은 타이머가 같은 길로 링크를 만든다.
    init(name: String, remaining: TimeInterval, total: TimeInterval, isRunning: Bool, now: Date = Date()) {
        let left = max(0, remaining)
        let running = isRunning && left > 0
        self.init(name: name, total: Int(total.rounded()),
                  endsAt: running ? now.addingTimeInterval(left) : nil,
                  pausedRemaining: running ? 0 : Int(left.rounded()))
    }

    init?(url: URL?) {
        guard let url, url.host == "appclip.apple.com",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        func number(_ key: String) -> Int? {
            guard let raw = items.first(where: { $0.name == key })?.value, raw.count <= 12 else { return nil }
            return Int(raw)
        }
        guard let total = number("t"), (1...Self.maxSeconds).contains(total) else { return nil }
        let name = items.first { $0.name == "n" }?.value ?? ""
        if let end = number("e") {
            // 2020년 이후 · 끝나는 날이 이틀 넘게 남지 않은 것만.
            guard end > 1_577_836_800, Double(end) < Date().timeIntervalSince1970 + 2 * 86_400 else { return nil }
            self.init(name: name, total: total, endsAt: Date(timeIntervalSince1970: TimeInterval(end)))
        } else {
            guard let left = number("r"), (0...total).contains(left) else { return nil }
            self.init(name: name, total: total, endsAt: nil, pausedRemaining: left)
        }
    }

    var url: URL {
        var parts = URLComponents(string: Self.base)!
        var items = parts.queryItems ?? []
        if !name.isEmpty { items.append(URLQueryItem(name: "n", value: name)) }
        items.append(URLQueryItem(name: "t", value: String(total)))
        if let endsAt {
            items.append(URLQueryItem(name: "e", value: String(Int(endsAt.timeIntervalSince1970))))
        } else {
            items.append(URLQueryItem(name: "r", value: String(pausedRemaining)))
        }
        parts.queryItems = items
        return parts.url!
    }

    var isRunning: Bool { endsAt != nil }

    func remaining(at now: Date) -> TimeInterval {
        guard let endsAt else { return TimeInterval(pausedRemaining) }
        return max(0, endsAt.timeIntervalSince(now))
    }

    func progress(at now: Date) -> Double {
        min(1, max(0, 1 - remaining(at: now) / TimeInterval(total)))
    }

    /// 보이지 않는 글자를 걷어 내고 40자로 자른다.
    private static func clean(_ text: String) -> String {
        let kept = text.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) }
        return String(String(kept).prefix(40)).trimmingCharacters(in: .whitespaces)
    }
}

#if os(iOS)
// MARK: 앱 클립 → 리모컨 앱

extension ClipInvite {
    private static let group = "group.com.leeo.StickyPresenter.Remote"
    private static let handoffKey = "clipInvite"

    /// 앱 클립이 담아 둔다 — 리모컨 앱을 받아 처음 열면 같은 타이머가 열린다(아직 끝나지 않았다면).
    func keepForApp() {
        UserDefaults(suiteName: Self.group)?.set(url.absoluteString, forKey: Self.handoffKey)
    }

    /// 리모컨 앱이 한 번 꺼내 간다.
    static func takeFromClip() -> ClipInvite? {
        guard let defaults = UserDefaults(suiteName: group), let text = defaults.string(forKey: handoffKey) else { return nil }
        defaults.removeObject(forKey: handoffKey)
        guard let invite = ClipInvite(url: URL(string: text)), invite.remaining(at: Date()) > 0 else { return nil }
        return invite
    }
}
#endif
