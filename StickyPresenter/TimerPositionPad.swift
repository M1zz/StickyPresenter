import SwiftUI
import AppKit

// MARK: - Timer Position Pad
//
// 타이머 패널 아래의 작은 화면 그림. 누른 자리로 타이머 창이 간다 — 화면 위의 타이머를 직접 잡지 않아도 된다.
// 리모컨의 위치 판(WidgetPositionPad)과 같은 좌표를 쓴다: 데스크탑 전체가 1×1, 창의 중심, y 는 위에서 아래로 (`ScreenMap`).
//
// 타이머가 여럿이면 판 위의 타이머를 눌러 고르고, 빈 곳을 누르면 고른 타이머가 간다.

struct TimerPositionPad: View {
    @ObservedObject var manager: TimerListManager
    @State private var selectedID: UUID?
    /// 창이 움직이거나 화면 배치가 바뀌면 다시 그린다 — 창의 자리는 SwiftUI 가 지켜보지 못한다.
    @State private var redraw = 0

    private var selected: TimerEntry? {
        manager.entries.first { $0.id == selectedID } ?? manager.entries.last
    }

    var body: some View {
        let _ = redraw
        let desktop = ScreenMap.desktop()
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(L("timer.position"))
                    .fontWeight(.semibold)
                if manager.entries.count > 1, let selected {
                    Text(selected.name)
                        .foregroundStyle(Color.accentColor)
                }
                Spacer(minLength: 0)
            }
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .accessibilityHidden(true)

            GeometryReader { geo in
                pad(desktop, in: geo.size)
            }
            .aspectRatio(CGFloat(desktop.aspect), contentMode: .fit)
            .frame(maxWidth: .infinity, maxHeight: 96)
            .help(L("timer.position.hint"))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L("timer.position"))
            .accessibilityValue(selected?.name ?? "")
            .accessibilityAction(named: Text(L("timer.position.topLeft"))) { moveInCurrentScreen(0, 0) }
            .accessibilityAction(named: Text(L("timer.position.topRight"))) { moveInCurrentScreen(1, 0) }
            .accessibilityAction(named: Text(L("timer.position.center"))) { moveInCurrentScreen(0.5, 0.5) }
            .accessibilityAction(named: Text(L("timer.position.bottomLeft"))) { moveInCurrentScreen(0, 1) }
            .accessibilityAction(named: Text(L("timer.position.bottomRight"))) { moveInCurrentScreen(1, 1) }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didMoveNotification), perform: redrawIfTimer)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResizeNotification), perform: redrawIfTimer)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)) { _ in
            redraw += 1
        }
    }

    private func redrawIfTimer(_ note: Notification) {
        if manager.entries.contains(where: { $0.widgetPanel === note.object as? NSWindow }) { redraw += 1 }
    }

    // MARK: 그림

    private func pad(_ desktop: RemoteDesktop, in size: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(desktop.screens) { screen in
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.primary.opacity(0.06))
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.primary.opacity(0.18)))
                    .frame(width: screen.width * size.width, height: screen.height * size.height)
                    .offset(x: screen.x * size.width, y: screen.y * size.height)
            }
            ForEach(manager.entries) { entry in
                if let rect = Self.box(of: entry, in: size) {
                    TimerPositionBox(entry: entry, isSelected: entry.id == selected?.id)
                        .frame(width: rect.width, height: rect.height)
                        .offset(x: rect.minX, y: rect.minY)
                }
            }
            PadMouse(onDown: { press(at: $0, in: size) }, onDrag: { move(to: $0, in: size) })
        }
    }

    /// 판 위에 그리는 타이머 자리. 화면이 크거나 여러 대여도 누를 수 있게 최소 크기를 준다.
    private static func box(of entry: TimerEntry, in size: CGSize) -> CGRect? {
        guard let place = ScreenMap.placement(of: entry.widgetPanel) else { return nil }
        let w = max(16, place.widthRatio * size.width), h = max(16, place.heightRatio * size.height)
        return CGRect(x: place.x * size.width - w / 2, y: place.y * size.height - h / 2, width: w, height: h)
    }

    // MARK: 옮기기

    /// 눌렀다. 끌기를 이어 가도 되면 true. 다른 타이머를 눌렀으면 옮기지 않고 고르기만 한다.
    private func press(at point: CGPoint, in size: CGSize) -> Bool {
        guard Gate.open(.positionPad) else { return false }
        if manager.entries.count > 1,
           let hit = manager.entries.last(where: { Self.box(of: $0, in: size)?.contains(point) == true }) {
            selectedID = hit.id
        } else {
            move(to: point, in: size)
        }
        return true
    }

    private func move(to point: CGPoint, in size: CGSize) {
        guard let selected, size.width > 0, size.height > 0 else { return }
        NoteManager.shared.moveWidget(for: selected,
                                      normalizedX: point.x / size.width, normalizedY: point.y / size.height)
    }

    /// 지금 있는 화면 안의 상대 위치(0…1)로. 가장자리는 `moveWidget` 이 창 크기만큼 안으로 들인다.
    private func moveInCurrentScreen(_ fx: Double, _ fy: Double) {
        guard Gate.open(.positionPad), let selected,
              let place = ScreenMap.placement(of: selected.widgetPanel),
              let screen = ScreenMap.desktop().screens.first(where: { $0.id == place.screenID }) else { return }
        NoteManager.shared.moveWidget(for: selected,
                                      normalizedX: screen.x + screen.width * fx,
                                      normalizedY: screen.y + screen.height * fy)
    }
}

/// 판 위의 타이머 하나. 고른 것은 채우고, 감춘 것은 점선으로 그린다.
private struct TimerPositionBox: View {
    @ObservedObject var entry: TimerEntry
    let isSelected: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 4)
            .fill(Color.accentColor.opacity(entry.isWidgetHidden ? 0.12 : isSelected ? 0.85 : 0.3))
            .overlay(RoundedRectangle(cornerRadius: 4)
                .strokeBorder(Color.accentColor,
                              style: StrokeStyle(lineWidth: 1.5, dash: entry.isWidgetHidden ? [3, 2] : [])))
    }
}

/// 판의 마우스. SwiftUI 제스처로 받으면 패널의 `isMovableByWindowBackground` 가 같은 끌기로 패널까지 옮긴다.
/// 발표 앱이 앞에 있어도 첫 클릭이 바로 듣게 한다.
private struct PadMouse: NSViewRepresentable {
    let onDown: (CGPoint) -> Bool
    let onDrag: (CGPoint) -> Void

    func makeNSView(context: Context) -> MouseView { MouseView() }
    func updateNSView(_ view: MouseView, context: Context) {
        view.onDown = onDown
        view.onDrag = onDrag
    }

    final class MouseView: NSView {
        var onDown: ((CGPoint) -> Bool)?
        var onDrag: ((CGPoint) -> Void)?
        private var isDragging = false

        override var isFlipped: Bool { true }
        override var mouseDownCanMoveWindow: Bool { false }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        private func point(_ event: NSEvent) -> CGPoint { convert(event.locationInWindow, from: nil) }
        override func mouseDown(with event: NSEvent) { isDragging = onDown?(point(event)) ?? false }
        override func mouseDragged(with event: NSEvent) { if isDragging { onDrag?(point(event)) } }
        override func mouseUp(with event: NSEvent) { isDragging = false }
    }
}
