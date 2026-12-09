import CoreGraphics

// 텔레프롬프터가 글을 올리는 셈 — 화면에 기대지 않아 테스트가 직접 검사한다 (TeleprompterView 가 쓴다).

enum TeleprompterScroll {
    /// 틱 간격. 재생 중에만 초당 60번 깨어난다.
    static let tick: Double = 1.0 / 60.0

    /// 끝으로 보는 자리. 마지막 줄이 화면 위쪽 40% 지점에 닿으면 끝난 것으로 본다 — 끝까지 밀어 올리면
    /// 빈 화면만 남아 발표자가 대본이 끝났는지 잠깐 헷갈린다.
    static func maxOffset(content: CGFloat, viewport: CGFloat) -> CGFloat {
        max(0, content - viewport * 0.4)
    }

    /// 한 틱 뒤의 자리. 속도(초당 픽셀)만큼 올라가되 끝을 넘지 않는다.
    static func step(_ offset: CGFloat, speed: Double, maxOffset: CGFloat) -> CGFloat {
        min(offset + CGFloat(speed * tick), maxOffset)
    }

    /// 이 자리면 재생을 저절로 멈춘다.
    static func reachedEnd(_ offset: CGFloat, maxOffset: CGFloat) -> Bool {
        offset >= maxOffset
    }
}
