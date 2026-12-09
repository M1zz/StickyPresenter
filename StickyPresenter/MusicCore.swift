import SwiftUI

// 배경음악의 판단만 모았다 — 소리를 내지 않아 테스트가 직접 검사한다 (TimerMusic.swift 가 쓴다).

// MARK: - Music Mood
// 분위기별로 폴더를 나눠, 사용자가 직접 넣은 음원을 골라 틀 수 있게 한다.
// 폴더명은 Finder에서 순서대로 보이도록 숫자 접두사를 붙인 영문 고정값.
enum MusicMood: String, CaseIterable, Identifiable {
    case focus      // 집중 — 잔잔한 반복, 가사 없음
    case calm       // 차분 — 앰비언트/피아노
    case jazz       // 재즈 — 카페 재즈, 보사노바
    case upbeat     // 활기 — 가벼운 팝/펑크

    var id: String { rawValue }

    /// 디스크상의 폴더명
    var folderName: String {
        switch self {
        case .focus:  return "1-Focus"
        case .calm:   return "2-Calm"
        case .jazz:   return "3-Jazz"
        case .upbeat: return "4-Upbeat"
        }
    }

    var label: String {
        switch self {
        case .focus:  return L("mood.focus")
        case .calm:   return L("mood.calm")
        case .jazz:   return L("mood.jazz")
        case .upbeat: return L("mood.upbeat")
        }
    }

    var icon: String {
        switch self {
        case .focus:  return "brain.head.profile"
        case .calm:   return "moon.stars.fill"
        case .jazz:   return "music.quarternote.3"
        case .upbeat: return "bolt.fill"
        }
    }

    var tint: Color {
        switch self {
        case .focus:  return Color(red: 0.35, green: 0.55, blue: 0.95)
        case .calm:   return Color(red: 0.55, green: 0.45, blue: 0.85)
        case .jazz:   return Color(red: 0.85, green: 0.55, blue: 0.25)
        case .upbeat: return Color(red: 0.95, green: 0.40, blue: 0.45)
        }
    }

    /// 툴팁·안내문에 쓰는 설명
    var hint: String {
        switch self {
        case .focus:  return L("mood.focus.hint")
        case .calm:   return L("mood.calm.hint")
        case .jazz:   return L("mood.jazz.hint")
        case .upbeat: return L("mood.upbeat.hint")
        }
    }
}

// MARK: - Follow Timer
/// "타이머와 함께 재생" 이 켜져 있을 때 타이머 상태에 맞춰 할 일.
enum MusicFollow: Equatable {
    case start, stop, keep

    static func decide(followsTimer: Bool, anyTimerRunning: Bool, isPlaying: Bool) -> MusicFollow {
        guard followsTimer else { return .keep }
        if anyTimerRunning { return isPlaying ? .keep : .start }
        return isPlaying ? .stop : .keep
    }
}

// MARK: - Fade
/// 소리를 부드럽게 올리고 내리는 배율(0...1) 램프. 실제 출력 = 볼륨 × 배율.
/// 켜고 끌 때 갑자기 소리가 바뀌지 않게 `duration` 동안 `step` 마다 같은 폭으로 옮긴다.
struct FadeRamp {
    static let step: TimeInterval = 1.0 / 30.0

    let target: Double
    /// 한 칸에 옮기는 폭. 0 이면 이미 그 자리다.
    let delta: Double

    init(from gain: Double, to target: Double, duration: TimeInterval = 0.8) {
        self.target = target
        delta = (target - gain) / (duration / Self.step)
    }

    var isInstant: Bool { delta == 0 }

    /// 한 칸 뒤의 배율과 끝났는지. 끝나면 정확히 목표에 멈춘다.
    func next(after gain: Double) -> (gain: Double, done: Bool) {
        let moved = gain + delta
        let done = delta > 0 ? moved >= target : moved <= target
        return (done ? target : moved, done)
    }
}
