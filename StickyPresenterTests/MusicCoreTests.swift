import XCTest
import AVFoundation

/// 핵심 기능 music: 타이머를 시작하면 기본 곡이 부드럽게 켜지고, 멈추면 부드럽게 꺼진다 (→ MusicCore.swift).
/// 실제 소리 대신 켜고 끄는 판단, 볼륨 램프, 앱에 담긴 기본 곡을 본다.
final class MusicCoreTests: XCTestCase {

    // MARK: 타이머를 따라 켜고 끄기

    func testTimerStartTurnsMusicOnAndStopTurnsItOff() {
        XCTAssertEqual(MusicFollow.decide(followsTimer: true, anyTimerRunning: true, isPlaying: false), .start)
        XCTAssertEqual(MusicFollow.decide(followsTimer: true, anyTimerRunning: false, isPlaying: true), .stop)
    }

    func testNothingChangesWhenAlreadyInStep() {
        XCTAssertEqual(MusicFollow.decide(followsTimer: true, anyTimerRunning: true, isPlaying: true), .keep)
        XCTAssertEqual(MusicFollow.decide(followsTimer: true, anyTimerRunning: false, isPlaying: false), .keep)
    }

    /// "타이머와 함께 재생" 을 끄면 타이머가 음악을 건드리지 않는다.
    func testFollowOffLeavesMusicAlone() {
        for running in [true, false] {
            for playing in [true, false] {
                XCTAssertEqual(MusicFollow.decide(followsTimer: false, anyTimerRunning: running, isPlaying: playing), .keep)
            }
        }
    }

    // MARK: 부드럽게

    /// 램프를 끝까지 돌려 지나간 배율을 모은다.
    private func run(_ ramp: FadeRamp, from gain: Double) -> [Double] {
        var gain = gain
        var steps: [Double] = []
        for _ in 0..<1000 {
            let (next, done) = ramp.next(after: gain)
            gain = next
            steps.append(gain)
            if done { return steps }
        }
        XCTFail("램프가 끝나지 않는다")
        return steps
    }

    func testFadeInRisesSmoothlyToFull() {
        let steps = run(FadeRamp(from: 0, to: 1), from: 0)
        XCTAssertEqual(steps.last, 1)
        // 0.8초 동안 30분의 1초마다 — 한 번에 확 켜지지 않는다.
        XCTAssertEqual(Double(steps.count) * FadeRamp.step, 0.8, accuracy: FadeRamp.step * 1.5)
        var previous = 0.0
        for g in steps {
            XCTAssertGreaterThan(g, previous)
            XCTAssertLessThanOrEqual(g - previous, 1.0 / 24 + 1e-9)
            XCTAssertLessThanOrEqual(g, 1)
            previous = g
        }
    }

    func testFadeOutFallsSmoothlyToSilence() {
        let steps = run(FadeRamp(from: 1, to: 0), from: 1)
        XCTAssertEqual(steps.last, 0)
        XCTAssertEqual(Double(steps.count) * FadeRamp.step, 0.8, accuracy: FadeRamp.step * 1.5)
        var previous = 1.0
        for g in steps {
            XCTAssertLessThan(g, previous)
            XCTAssertGreaterThanOrEqual(g, 0)
            previous = g
        }
    }

    func testFadeToWhereItIsIsInstant() {
        XCTAssertTrue(FadeRamp(from: 1, to: 1).isInstant)
        XCTAssertFalse(FadeRamp(from: 0.4, to: 0).isInstant)
    }

    // MARK: 기본 곡

    /// 새로 설치해도 바로 틀 곡이 분위기마다 있고, 실제로 열리는 오디오다.
    func testEveryMoodHasPlayableBundledTracks() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("BundledMusic", isDirectory: true)
        for mood in MusicMood.allCases {
            let folder = root.appendingPathComponent(mood.folderName, isDirectory: true)
            let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil,
                                                                    options: [.skipsHiddenFiles])
            XCTAssertFalse(files.isEmpty, "\(mood.folderName) 에 기본 곡이 없다")
            for file in files {
                let audio = try AVAudioFile(forReading: file)
                XCTAssertGreaterThan(audio.length, 0, file.lastPathComponent)
            }
        }
    }
}
