import SwiftUI
import AppKit
import Combine
import UniformTypeIdentifiers
import LeeoKit

// MARK: - Screen Map
//
// 리모컨(iOS)과 주고받는 위치 좌표를 다루는 유일한 곳.
// **모든 화면을 감싸는 사각형**을 1×1 로 놓고 재는데, 화면 한 대를 기준으로 삼으면
// 확장 디스플레이에서 옆 화면으로 넘어갈 방법이 없기 때문이다.
//
// AppKit 전역 좌표는 주 화면 왼쪽 아래가 원점이고 y 가 위로 자란다.
// 리모컨 규약은 왼쪽 **위**가 원점이고 y 가 아래로 자란다. 그 뒤집기를 여기서만 한다 —
// 보고하는 쪽과 적용하는 쪽이 각자 뒤집으면 부호 하나만 어긋나도 조용히 엇나간다.
enum ScreenMap {

    /// 붙어 있는 모든 화면의 `visibleFrame` 을 감싸는 사각형.
    /// `frame` 이 아니라 `visibleFrame` 인 이유: 창을 놓을 수 있는 영역만 다루면
    /// 메뉴 막대·Dock 뒤로 창이 숨는 자리를 리모컨에서 가리킬 수 없다.
    static func desktopBounds() -> CGRect {
        let frames = NSScreen.screens.map(\.visibleFrame)
        guard let first = frames.first else { return .zero }
        return frames.dropFirst().reduce(first) { $0.union($1) }
    }

    /// 새 창을 놓을 기본 화면의 `visibleFrame`. 화면 정보를 못 얻으면(디스플레이가 잠든 채
    /// 로그인 항목으로 켜질 때 등) `.zero` 를 돌려준다 — 화면 배열을 바로 첨자로 읽으면 트랩한다.
    static func mainVisibleFrame() -> CGRect {
        (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? .zero
    }

    /// `mainVisibleFrame` 의 `frame` 판. 비어 있으면 흔한 노트북 해상도로 가정한다 —
    /// 창을 어딘가에는 놓아야 하고, 화면이 붙으면 사용자가 옮길 수 있다.
    static func mainFrame() -> CGRect {
        let frame = (NSScreen.main ?? NSScreen.screens.first)?.frame ?? .zero
        return frame.isEmpty ? CGRect(x: 0, y: 0, width: 1440, height: 900) : frame
    }

    /// 리모컨에 보낼 화면 배치.
    static func desktop() -> RemoteDesktop {
        let bounds = desktopBounds()
        guard bounds.width > 0, bounds.height > 0 else {
            return RemoteDesktop(aspect: 16.0 / 10.0, screens: [])
        }
        let screens = NSScreen.screens.enumerated().map { index, screen -> RemoteScreen in
            let f = screen.visibleFrame
            return RemoteScreen(
                id: index,
                x: Double((f.minX - bounds.minX) / bounds.width),
                // 좌상단 — AppKit 의 maxY 가 위쪽 변이다.
                y: Double((bounds.maxY - f.maxY) / bounds.height),
                width: Double(f.width / bounds.width),
                height: Double(f.height / bounds.height),
                isMain: screen == NSScreen.main
            )
        }
        return RemoteDesktop(aspect: Double(bounds.width / bounds.height), screens: screens)
    }

    /// 창이 놓인 자리를 정규화 값으로 옮긴다. 리모컨과 타이머 패널의 위치 판이 함께 쓴다.
    static func placement(of panel: NSWindow?) -> RemotePlacement? {
        guard let panel else { return nil }
        let bounds = desktopBounds()
        guard bounds.width > 0, bounds.height > 0 else { return nil }

        let frame = panel.frame
        let x = (frame.midX - bounds.minX) / bounds.width
        // AppKit 은 y 가 위로 자란다. 규약대로 위에서 아래로 뒤집는다.
        let y = (bounds.maxY - frame.midY) / bounds.height
        let screenID = NSScreen.screens.firstIndex(where: { $0 == panel.screen }) ?? 0

        // 창이 데스크탑 밖으로 나가 있어도 판 안에는 그려져야 한다 (되찾을 수 있게).
        return RemotePlacement(
            x: Double(max(0, min(1, x))),
            y: Double(max(0, min(1, y))),
            widthRatio: Double(min(1, frame.width / bounds.width)),
            heightRatio: Double(min(1, frame.height / bounds.height)),
            screenID: screenID
        )
    }

    /// 정규화 좌표 → AppKit 전역 좌표.
    static func point(x: CGFloat, y: CGFloat) -> CGPoint {
        let bounds = desktopBounds()
        return CGPoint(x: bounds.minX + max(0, min(1, x)) * bounds.width,
                       y: bounds.maxY - max(0, min(1, y)) * bounds.height)   // y 뒤집기
    }

    /// 그 점을 품은 화면. 화면 크기가 달라 생기는 틈에 떨어지면 가장 가까운 화면으로 보낸다 —
    /// 배치에 따라 어느 화면에도 속하지 않는 자리가 실제로 생긴다.
    static func screen(nearest point: CGPoint) -> NSScreen? {
        if let hit = NSScreen.screens.first(where: { $0.visibleFrame.contains(point) }) { return hit }
        return NSScreen.screens.min { a, b in
            distance(from: point, to: a.visibleFrame) < distance(from: point, to: b.visibleFrame)
        }
    }

    private static func distance(from point: CGPoint, to rect: CGRect) -> CGFloat {
        let dx = max(rect.minX - point.x, 0, point.x - rect.maxX)
        let dy = max(rect.minY - point.y, 0, point.y - rect.maxY)
        return dx * dx + dy * dy      // 비교만 하므로 제곱근은 생략
    }
}

// MARK: - Note Manager
class NoteManager: ObservableObject {
    static let shared = NoteManager()

    @Published var notes: [StickyNote] = []
    /// 새 노트의 기본 색. 메뉴에서 고른 값을 다음 실행에도 기억한다.
    @Published var defaultColor: NoteColor = NoteColor(
        rawValue: UserDefaults.standard.string(forKey: "note.defaultColor") ?? ""
    ) ?? .yellow {
        didSet { UserDefaults.standard.set(defaultColor.rawValue, forKey: "note.defaultColor") }
    }

    // MARK: 화면 공유에서 숨기기 (Pro)
    // 스위치는 하나다 — 메뉴와 대본 창의 눈 버튼이 같은 값을 바꾸고, 노트와 대본 창이 함께 따른다.
    // 타이머 창은 청중에게 보여 주는 창이라 따르지 않는다.

    /// 지금 실제로 숨기고 있는가 (켜 두었고 Pro 가 열려 있다).
    @Published private(set) var hidesFromSharing = false
    /// 사용자가 켜 둔 값. 다음 실행에도 기억한다.
    @Published private var wantsHiddenFromSharing = UserDefaults.standard.bool(forKey: "hiddenFromSharing") {
        didSet { UserDefaults.standard.set(wantsHiddenFromSharing, forKey: "hiddenFromSharing") }
    }

    func toggleHidesFromSharing() {
        if hidesFromSharing {
            wantsHiddenFromSharing = false
        } else if Gate.open(.hideScript) {
            wantsHiddenFromSharing = true
        }
    }

    /// 스위치나 요금제가 바뀌면 떠 있는 창에 바로 반영한다.
    private func followSharingSwitch() {
        MainActor.assumeIsolated {
            let purchases = Purchases.shared
            $wantsHiddenFromSharing
                .combineLatest(purchases.$tier, purchases.$gatesActive)
                .map { wants, tier, gatesActive in
                    wants && PlanEntitlement.allows(.hideScript, tier: tier, gatesActive: gatesActive)
                }
                .removeDuplicates()
                .sink { [weak self] hidden in
                    guard let self else { return }
                    hidesFromSharing = hidden
                    for panel in notes.compactMap(\.panel) + [teleprompterPanel].compactMap({ $0 }) {
                        FloatingPanel.setHiddenFromSharing(hidden, on: panel)
                    }
                }
                .store(in: &sharingSwitch)
        }
    }
    private var sharingSwitch: Set<AnyCancellable> = []

    // MARK: 저장
    private let store = NoteFileStore.default
    /// 닫은 노트 — 메뉴의 "닫은 노트 다시 열기"가 꺼내 쓴다. 노트와 같은 파일에 저장된다.
    private var recentlyClosed: [NoteRecord] = []
    /// 노트 내용이 바뀔 때마다 저장을 예약하는 구독, 창 이동·크기 변경 관찰자.
    private var noteObservers: [UUID: [Any]] = [:]
    private var pendingSave: DispatchWorkItem?

    /// 되살릴 노트가 있는지 — 메뉴 항목을 켜고 끄는 데 쓴다.
    var canReopenClosedNote: Bool { !recentlyClosed.isEmpty }

    private var teleprompterPanel: NSPanel?
    private var timerListPanel: NSPanel?
    private var timerWidgetWindows: [UUID: NSWindow] = [:]
    private var timerPresentationWindows: [UUID: NSWindow] = [:]
    let timerListManager = TimerListManager()

    init() {
        followSharingSwitch()
        timerListManager.onAdd = { [weak self] entry in
            self?.showTimerWidget(for: entry)
        }
        timerListManager.onRemove = { [weak self] entry in
            guard let self else { return }

            // entry.invalidate()는 TimerListManager.remove()에서 이미 호출됨.
            // (isInvalidated = true, ticker 중단 완료)
            // 여기서는 widgetPanel 참조 해제 + 윈도우 정리만 담당.
            entry.widgetPanel = nil

            // dictionary에서 제거해 소유권을 로컬로 이전
            let widgetWindow       = timerWidgetWindows.removeValue(forKey: entry.id)
            let presentationWindow = timerPresentationWindows.removeValue(forKey: entry.id)

            // NSHostingView를 동기적으로 해제 → @ObservedObject 구독 즉시 취소.
            // 이후 entries.removeAll 이 TimerListView 를 재렌더할 때
            // entry.objectWillChange 구독자 목록이 이미 비어있으므로 안전.
            widgetWindow?.contentView = nil
            presentationWindow?.contentView = nil

            // close()는 다음 런루프로 지연 — 빈 window 닫기이므로 SwiftUI 없음.
            DispatchQueue.main.async {
                widgetWindow?.close()
                presentationWindow?.close()
            }
        }
    }

    // MARK: - Create timer widget window (NSWindow for AirPlay/screen sharing support)
    private func createTimerWidgetWindow(frame: NSRect) -> NSWindow {
        // .resizable 을 넣지 말 것.
        // 넣으면 AppKit이 창 가장자리에 자체 리사이즈 추적을 설치하는데, 그 띠가
        // 우하단 그립(ResizeHandleNSView)과 겹쳐 같은 모서리에 리사이저가 둘이 된다.
        // AppKit 쪽은 반대편 모서리를 고정하고 우리 쪽은 상단을 고정하므로,
        // 그립의 어느 지점을 눌렀느냐에 따라 창이 다르게 움직인다.
        // 리사이즈는 ResizeHandleNSView 하나로만 처리한다.
        let window = NSWindow(
            contentRect: frame,
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.maximumWindow)))
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        // 끌어 옮기기는 TimerWidgetView 의 WindowDraggable 이 맡는다 (macOS 15+).
        // 둘 다 켜 두면 한 번의 끌기를 AppKit 과 제스처가 함께 처리해 창이 엉뚱하게 움직인다.
        window.isMovableByWindowBackground = WindowDraggable.usesWindowBackground
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.sharingType = .readOnly  // AirPlay / 화면 공유 윈도우 목록에 노출
        window.isReleasedWhenClosed = false  // Swift ARC와 충돌 방지 (이중 해제 크래시)
        return window
    }

    // MARK: - Create timer list panel (with native chrome)
    private func createTimerListPanel(frame: NSRect) -> NSPanel {
        let panel = NSPanel(
            contentRect: frame,
            styleMask: [.nonactivatingPanel, .titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        // 높이는 .floating(일반 창 바로 위) — 전체 화면 발표 위에 뜨는 것은 fullScreenAuxiliary 가 맡는다.
        // (예전 '.maximumWindow' 줄은 이 줄이 곧바로 덮어써서 쓰이지 않았다 — 2026-12-11 지움, 동작 그대로)
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.title = L("window.timers")
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.worksWhenModal = true
        panel.isReleasedWhenClosed = false  // Swift ARC와 충돌 방지 (이중 해제 크래시)
        return panel
    }

    // MARK: - Add Note
    func addNote(text: String, color: NoteColor, position: CGPoint, size: CGSize = CGSize(width: 280, height: 220)) {
        let note = StickyNote(text: text, color: color, position: position, size: size)
        notes.append(note)
        showNote(note)
        scheduleSave()
    }

    /// 기본 화면의 무작위 자리에 새 노트를 만든다. (메뉴 · 단축키 · 타이머 패널 버튼 공용)
    /// 무료 한도(5장)에 닿았으면 만들지 않고 페이월을 연다 — 이미 붙은 노트는 그대로 쓴다.
    func addNoteAtRandomPosition(text: String = "") {
        guard Gate.admitsNote(having: notes.count) else { return }
        let size = CGSize(width: 280, height: 220)
        let origin = randomNoteOrigin(in: ScreenMap.mainVisibleFrame(), noteSize: size)
        addNote(text: text, color: defaultColor, position: origin, size: size)
        LeeoAnalyticsCenter.track(.custom(name: "note_created", parameters: [:]))
    }

    // MARK: - Persistence

    /// 지난 실행의 노트를 되살린다. 되살린 노트가 있으면 true.
    ///
    /// 앱 시작 때 한 번만 부른다. 저장 파일이 깨져 있었다면 옆에 옮겨 두고 알린다 —
    /// 조용히 빈 화면으로 시작하면 사용자는 노트가 왜 사라졌는지 알 길이 없다.
    @discardableResult
    func restoreNotes() -> Bool {
        switch store.load() {
        case .empty:
            return false
        case .recovered(let backup):
            let alert = NSAlert()
            alert.messageText = L("alert.notesCorrupt.title")
            alert.informativeText = L("alert.notesCorrupt.message", backup.lastPathComponent)
            alert.alertStyle = .warning
            alert.addButton(withTitle: L("alert.ok"))
            alert.addButton(withTitle: L("alert.notesCorrupt.reveal"))
            NSApp.activate(ignoringOtherApps: true)
            if alert.runModal() == .alertSecondButtonReturn {
                NSWorkspace.shared.activateFileViewerSelecting([backup])
            }
            return false
        case .loaded(let archive):
            recentlyClosed = archive.recentlyClosed
            for record in archive.notes where !notes.contains(where: { $0.id == record.id }) {
                let note = StickyNote(record: record)
                placeOnVisibleScreen(note)
                notes.append(note)
                showNote(note)
            }
            return !archive.notes.isEmpty
        }
    }

    /// 저장된 자리가 지금 붙은 화면 밖이면 기본 화면 안으로 데려온다.
    private func placeOnVisibleScreen(_ note: StickyNote) {
        let frame = visibleNoteFrame(CGRect(origin: note.position, size: note.size),
                                     screens: NSScreen.screens.map(\.visibleFrame),
                                     fallback: ScreenMap.mainVisibleFrame())
        note.position = frame.origin
        note.size = frame.size
    }

    /// 잠시 뒤 한 번에 저장한다. 타이핑처럼 잦은 변경이 매번 디스크를 건드리지 않게 모은다.
    func scheduleSave() {
        pendingSave?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.saveNow() }
        pendingSave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
    }

    /// 지금 바로 저장한다. 앱이 끝날 때처럼 기다릴 수 없을 때 쓴다.
    func saveNow() {
        pendingSave?.cancel()
        pendingSave = nil
        let archive = NoteArchive(notes: notes.map(\.record), recentlyClosed: recentlyClosed)
        do {
            try store.save(archive)
            NoteLibrary.reindex(archive.notes)   // Siri · Spotlight 가 지금 노트를 찾게 (→ AppShortcuts.swift)
        } catch {
            NSLog("StickyPresenter: failed to save notes — \(error.localizedDescription)")
        }
    }

    /// 노트의 변경(글·색·투명도·잠금)과 창의 이동·크기 변경을 저장으로 잇는다.
    private func observe(_ note: StickyNote, panel: NSPanel) {
        stopObserving(note)
        let change = note.objectWillChange.sink { [weak self] _ in self?.scheduleSave() }
        let center = NotificationCenter.default
        let frameChanged: (Notification) -> Void = { [weak self, weak note, weak panel] _ in
            guard let note, let panel else { return }
            note.position = panel.frame.origin
            note.size = panel.frame.size
            self?.scheduleSave()
        }
        let moved = center.addObserver(forName: NSWindow.didMoveNotification, object: panel,
                                       queue: .main, using: frameChanged)
        let resized = center.addObserver(forName: NSWindow.didEndLiveResizeNotification, object: panel,
                                         queue: .main, using: frameChanged)
        noteObservers[note.id] = [change, moved, resized]
    }

    private func stopObserving(_ note: StickyNote) {
        for token in noteObservers.removeValue(forKey: note.id) ?? [] {
            if let cancellable = token as? AnyCancellable {
                cancellable.cancel()
            } else {
                NotificationCenter.default.removeObserver(token)
            }
        }
    }

    // MARK: - Export / Import

    /// 지금 붙은 노트를 파일 하나로 저장한다. 다른 Mac 에서 `importNotes()` 로 그대로 되살린다.
    /// 기본 내보내기라 칸과 상관없이 열려 있다.
    func exportNotes() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = L("notes.export.filename")
        panel.allowedContentTypes = [.json]
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            try encoder.encode(NoteArchive(notes: notes.map(\.record))).write(to: url, options: .atomic)
        } catch {
            inform(L("notes.export.failed"), error.localizedDescription)
        }
    }

    /// 내보낸 파일의 노트를 화면에 다시 붙인다. 이미 붙어 있는 노트는 건너뛴다.
    /// 무료 한도(5장)를 넘게 되면 하나도 붙이지 않고 페이월을 연다 — 파일은 그대로 남아 있다.
    func importNotes() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let data = try? Data(contentsOf: url),
              let archive = try? JSONDecoder().decode(NoteArchive.self, from: data) else {
            inform(L("notes.import.failed"), L("notes.import.failed.detail"))
            return
        }
        let fresh = archive.notes.filter { record in !notes.contains { $0.id == record.id } }
        guard !fresh.isEmpty else {
            inform(L("notes.import.nothing"), nil)
            return
        }
        guard Gate.admitsNote(having: notes.count + fresh.count - 1) else { return }
        for record in fresh {
            let note = StickyNote(record: record)
            placeOnVisibleScreen(note)
            notes.append(note)
            showNote(note)
        }
        scheduleSave()
        inform(L("notes.import.done", fresh.count), nil)
    }

    private func inform(_ title: String, _ detail: String?) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail ?? ""
        alert.addButton(withTitle: L("alert.ok"))
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    // MARK: - Reopen Closed Note

    /// 가장 최근에 닫은 노트를 원래 자리에 다시 띄운다.
    func reopenLastClosedNote() {
        var archive = NoteArchive(recentlyClosed: recentlyClosed)
        guard let record = archive.popClosed() else { return }
        recentlyClosed = archive.recentlyClosed
        let note = StickyNote(record: record)
        placeOnVisibleScreen(note)
        notes.append(note)
        showNote(note)
        scheduleSave()
    }

    private func stashClosed(_ closing: [StickyNote]) {
        var archive = NoteArchive(recentlyClosed: recentlyClosed)
        archive.stashClosed(closing.map(\.record))
        recentlyClosed = archive.recentlyClosed
    }

    // MARK: - Show Single Note
    func showNote(_ note: StickyNote) {
        if note.panel != nil { note.panel?.orderFront(nil); return }
        let frame = NSRect(x: note.position.x, y: note.position.y, width: note.size.width, height: note.size.height)
        let panel = FloatingPanel.make(frame: frame)
        FloatingPanel.setHiddenFromSharing(hidesFromSharing, on: panel)
        panel.alphaValue = note.opacity
        panel.minSize = NSSize(width: 200, height: 150)
        panel.contentView = NSHostingView(rootView:
            StickyNoteView(note: note, onClose: { [weak self] in
                // 버튼 액션 클로저가 완전히 끝난 뒤 제거 — 동기 호출 시
                // note.panel = nil이 NSPanel을 즉시 해제해 뷰 계층 붕괴 → CRASH
                DispatchQueue.main.async {
                    self?.removeNote(note)
                }
            }, onColorChange: { newColor in
                note.color = newColor
            })
        )
        panel.orderFront(nil)
        note.panel = panel
        observe(note, panel: panel)
    }

    func showAllNotes() { for note in notes { showNote(note) } }
    func hideAllNotes() { for note in notes { note.panel?.orderOut(nil) } }

    /// 노트를 닫는다. 글이 있던 노트는 되살리기 목록에 남는다 — 발표 중 손이 미끄러져
    /// 닫기 버튼을 눌러도 메뉴의 "닫은 노트 다시 열기"로 그대로 돌아온다.
    func removeNote(_ note: StickyNote) {
        stashClosed([note])     // 창이 닫히기 전에 — 저장 형태가 창의 실제 자리를 읽는다
        stopObserving(note)
        let panel = note.panel
        note.panel = nil
        // contentView = nil 동기 실행: SwiftUI 구독 즉시 해제 후 notes 변경
        panel?.contentView = nil
        notes.removeAll { $0.id == note.id }
        DispatchQueue.main.async { panel?.close() }
        scheduleSave()
    }

    func removeAllNotes() {
        stashClosed(notes)
        notes.forEach(stopObserving)
        let panelsToClose = notes.compactMap { $0.panel }
        for note in notes { note.panel = nil }
        // contentView = nil 동기 실행 후 notes 변경
        panelsToClose.forEach { $0.contentView = nil }
        notes.removeAll()
        DispatchQueue.main.async { panelsToClose.forEach { $0.close() } }
        scheduleSave()
    }

    // MARK: - Global Hotkey toggle (⌘⌃T)
    func toggleTimerHotkey() {
        // 타이머가 없으면 → 설정 뷰 열기
        if timerListManager.entries.isEmpty {
            openTimerList()
            return
        }

        // 위젯 중 하나라도 보이면 → 전체 hide (리스트 패널은 유지)
        let anyWidgetVisible = timerWidgetWindows.values.contains { $0.isVisible }
        if anyWidgetVisible {
            timerWidgetWindows.values.forEach { $0.orderOut(nil) }
            // 설정 뷰는 항상 보이도록
            timerListPanel?.orderFront(nil)
        } else {
            // 숨겨진 위젯 → 다시 보이기 + 설정 뷰 포커스
            timerWidgetWindows.values.forEach { $0.orderFront(nil) }
            timerListPanel?.orderFront(nil)
        }
    }

    // MARK: - Timer List
    func openTimerList() {
        if let existing = timerListPanel {
            existing.orderFront(nil)
            return
        }
        let sf = ScreenMap.mainFrame()
        let w: CGFloat = 360, h: CGFloat = 500   // 행 하나와 위치 판이 함께 보이는 높이
        let frame = NSRect(x: sf.maxX - w - 40, y: sf.maxY - h - 80, width: w, height: h)
        let panel = createTimerListPanel(frame: frame)
        panel.minSize = NSSize(width: 320, height: 220)

        panel.contentView = NSHostingView(rootView: TimerListView(manager: timerListManager))
        panel.orderFront(nil)
        timerListPanel = panel

        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: panel, queue: .main) { [weak self] _ in
            self?.timerListPanel = nil
        }
    }

    // MARK: - Pomodoro
    /// 타이머 패널을 띄우고 집중 구간부터 도는 뽀모도로를 시작한다. (메뉴바 · 단축키용)
    func startPomodoro(_ config: PomodoroConfig = .classic) {
        openTimerList()
        let entry = TimerEntry(
            name: config.label,
            targetSeconds: config.seconds(for: .focus),
            pomodoro: config
        )
        entry.setRunning(true)
        timerListManager.add(entry)
        PomodoroInputTip.record(isPomodoro: true)
    }

    // MARK: - Timer Widget
    func showTimerWidget(for entry: TimerEntry) {
        let sf = ScreenMap.mainFrame()
        let side: CGFloat = 200   // 시간만 표시하는 정사각형 위젯
        let offset = CGFloat(timerWidgetWindows.count) * 24
        let x = sf.maxX - side - 360 - offset
        let y = sf.maxY - side - 80 - offset

        let frame = NSRect(x: x, y: y, width: side, height: side)
        let window = createTimerWidgetWindow(frame: frame)
        window.alphaValue = 1.0
        window.minSize = NSSize(width: 120, height: 120)
        // aspectRatio 는 설정하지 않는다 — AppKit의 리사이즈 경로에서만 의미가 있고,
        // 우리가 직접 계산해 넘기는 setFrame 값과 어긋날 여지만 남는다.
        // 정사각 비율은 ResizeHandleNSView 가 시작 시점의 비율을 잡아 직접 유지한다.
        window.title = L("window.timer.named", entry.name)

        // 위젯의 닫기는 패널의 "감추기"와 같다 — 창만 숨기고 타이머는 계속 돈다.
        // 타이머까지 지우면 되돌릴 수 없으니, 패널의 "보이기"로 그 자리에 다시 띄울 수 있게 둔다.
        let widgetHostingView = NSHostingView(rootView:
            TimerWidgetView(entry: entry, onClose: { [weak entry] in
                entry?.widgetPanel?.orderOut(nil)
                entry?.isWidgetHidden = true
            })
        )
        widgetHostingView.wantsLayer = true
        widgetHostingView.layer?.backgroundColor = CGColor(gray: 0, alpha: 0)
        // SwiftUI가 창 크기에 관여하지 못하게 끊는다 (제목 있는 창과 동일).
        // 기본값이면 NSHostingView가 콘텐츠의 이상적/최소 크기로 제약을 걸어,
        // 리사이즈 중 우리가 넘긴 프레임 위에 자기 크기를 덧씌울 수 있다.
        if #available(macOS 13.0, *) { widgetHostingView.sizingOptions = [] }
        window.contentView = widgetHostingView
        window.orderFront(nil)
        entry.widgetPanel = window
        timerWidgetWindows[entry.id] = window
    }

    /// 타이머 창을 프리셋 크기(S/M/L)로 맞춘다.
    /// **좌상단을 고정**해 모서리 드래그와 같은 기준으로 커지고 작아진다 —
    /// 크기만 바뀌고 창이 튀어 다른 자리로 가지 않는다.
    /// 위젯 창과 (열려 있다면) 제목 있는 창을 함께 맞춘다.
    func setWidgetSize(_ size: WidgetSize, for entry: TimerEntry) {
        entry.widgetSize = size
        let side = size.side

        for window in [entry.widgetPanel, timerPresentationWindows[entry.id]].compactMap({ $0 }) {
            let content = window.contentRect(forFrameRect: window.frame)
            let newContent = NSRect(x: content.minX,
                                    y: content.maxY - side,   // 윗변 고정
                                    width: side, height: side)
            window.setFrame(window.frameRect(forContentRect: newContent),
                            display: true, animate: true)
        }
    }

    /// 카멜레온 샘플링에서 제외할 창 목록 — 타이머 위젯 창과 제목 있는 타이머 창 전부.
    /// 자기 자신이 캡처에 들어가면 자기 색을 다시 읽어 칠하는 피드백 루프가 생긴다.
    func allTimerWindows() -> [NSWindow] {
        Array(timerWidgetWindows.values) + Array(timerPresentationWindows.values)
    }

    // MARK: - Snap widget next to the timer list panel
    func snapWidgetToPanel(for entry: TimerEntry) {
        guard let widgetPanel = entry.widgetPanel,
              let listPanel = timerListPanel else { return }

        let listFrame = listPanel.frame
        let wSize = widgetPanel.frame.size
        let gap: CGFloat = 8

        // 패널 왼쪽에 붙이되, 인덱스별로 위에서 아래로 쌓기
        let index = CGFloat(timerListManager.entries.firstIndex { $0.id == entry.id } ?? 0)
        let x = listFrame.minX - wSize.width - gap
        let y = listFrame.maxY - wSize.height - index * (wSize.height + gap)

        // 화면 안으로 클램핑
        let sf = widgetPanel.screen?.visibleFrame ?? ScreenMap.mainVisibleFrame()
        let clampedX = max(sf.minX, min(x, sf.maxX - wSize.width))
        let clampedY = max(sf.minY, min(y, sf.maxY - wSize.height))

        widgetPanel.setFrameOrigin(NSPoint(x: clampedX, y: clampedY))
        widgetPanel.orderFront(nil)
        if entry.isWidgetHidden {
            entry.isWidgetHidden = false
        }
    }

    // MARK: - Move widget from the position pad
    /// 리모컨이나 타이머 패널의 위치 판에서 넘어온 정규화 좌표로 위젯 창을 옮긴다.
    /// 좌표는 창의 **중심**을 가리키고, 기준은 데스크탑 전체다 (`ScreenMap`).
    /// 다른 화면 영역을 가리키면 그 화면으로 넘어간다 — 확장 디스플레이에서
    /// 노트북 화면과 빔프로젝터 사이를 오가는 게 이 기능의 주 용도다.
    ///
    /// 넘어간 뒤의 자르기는 **도착한 화면**의 `visibleFrame` 기준이다.
    /// 데스크탑 전체 사각형으로 자르면, 화면 크기가 다를 때 생기는 빈 구석에
    /// 창을 놓을 수 있게 되어 창이 아무 화면에도 안 보이게 된다.
    ///
    /// 감춰진 위젯도 자리는 옮겨 둔다 — 다시 보이게 했을 때 옮겨 놓은 곳에 뜨는 편이 자연스럽다.
    /// 다만 `orderFront` 는 하지 않는다. 위치를 옮겼다고 감춘 창이 튀어나오면 놀란다.
    func moveWidget(for entry: TimerEntry, normalizedX nx: CGFloat, normalizedY ny: CGFloat) {
        guard let panel = entry.widgetPanel else { return }

        let target = ScreenMap.point(x: nx, y: ny)
        guard let screen = ScreenMap.screen(nearest: target) else { return }
        let sf = screen.visibleFrame
        let size = panel.frame.size

        // 창 전체가 그 화면 안에 들어오도록 자른다.
        // 창이 화면보다 크면 min 이 max 를 넘어서므로 max 를 나중에 적용해 왼쪽 위에 붙인다.
        let x = max(sf.minX, min(target.x - size.width / 2, sf.maxX - size.width))
        let y = max(sf.minY, min(target.y - size.height / 2, sf.maxY - size.height))

        panel.setFrameOrigin(NSPoint(x: x, y: y))
        if !entry.isWidgetHidden { panel.orderFront(nil) }
    }

    // MARK: - Open timer in a titled window (for AirPlay / screen sharing)
    func openTimerWindow(for entry: TimerEntry) {
        // 이미 열려 있으면 앞으로
        if let existing = timerPresentationWindows[entry.id] {
            existing.orderFront(nil)
            return
        }
        var sf = ScreenMap.mainVisibleFrame()
        if sf.isEmpty { sf = ScreenMap.mainFrame() }
        let side: CGFloat = 200   // 타이머 콘텐츠 정사각형 크기
        let frame = NSRect(x: sf.midX - side / 2, y: sf.midY - side / 2, width: side, height: side)

        // 실제 타이틀 윈도우 — 화면 미러링/공유의 "윈도우 추가" 목록에 이름과 함께 잡힘.
        // fullSizeContentView는 일부러 빼야 콘텐츠(타이머)가 제목표시줄만큼 늘어나지 않고
        // setContentSize로 지정한 정사각형이 그대로 유지됨.
        // 위젯 창과 같은 이유로 `.resizable` 을 넣지 않는다 — AppKit이 가장자리에 자체 리사이즈
        // 추적을 설치하면 우하단 그립(ResizeHandleNSView)과 리사이저가 둘이 되어,
        // 누른 지점에 따라 창이 다르게 움직이고 끈 것보다 크게 자란다.
        // `contentAspectRatio` 도 같은 이유로 설정하지 않는다: AppKit이 우리가 계산해 넘긴
        // 프레임을 다시 정사각형으로 늘려 크기가 부풀었다. 정사각 비율은 그립이 직접 유지한다.
        // `.miniaturizable` 은 넣지 않는다. 버튼을 숨겨도 ⌘M 은 살아 있는데, 이 앱은
        // `.accessory` 라 Dock 아이콘이 없다 — 최소화한 타이머를 되찾을 길이 마땅치 않다.
        // `.closable` 은 버튼을 숨겨도 ⌘W 를 살려 두므로 남긴다.
        let window = NSWindow(
            contentRect: frame,
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = entry.name.isEmpty ? L("window.timer") : L("window.timer.named", entry.name)  // 캡처 목록용 이름(보이진 않음)
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        // 끌어 옮기기는 TimerWidgetView 의 WindowDraggable 이 맡는다 (macOS 15+).
        // 둘 다 켜 두면 한 번의 끌기를 AppKit 과 제스처가 함께 처리해 창이 엉뚱하게 움직인다.
        window.isMovableByWindowBackground = WindowDraggable.usesWindowBackground
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden        // 제목 텍스트 숨김
        window.isOpaque = false                 // 윗부분(제목표시줄) 투명
        window.backgroundColor = .clear
        window.sharingType = .readOnly
        window.isReleasedWhenClosed = false  // Swift ARC와 충돌 방지 (이중 해제 크래시)

        // 신호등 버튼을 숨긴다. 발표 화면에 띄우는 창이라 macOS 크롬이 그대로 보이면
        // 다른 창들과 달리 이것만 앱 창처럼 튄다 (스티키 노트도 같은 이유로 숨긴다).
        //
        // `.titled` 자체는 유지해야 한다 — borderless 창은 화면 공유·AirPlay 의
        // "윈도우 추가" 목록에 이름을 달고 올라오지 않는다. 이 창이 존재하는 이유가 그거다.
        window.standardWindowButton(.closeButton)?.isHidden = true
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true

        // 타이틀바 닫기 버튼을 숨겼으니 닫을 길을 대신 준다 —
        // 위젯 창과 같은, 호버하면 우상단에 뜨는 X 다.
        let hostingView = NSHostingView(rootView:
            TimerWidgetView(entry: entry, onClose: { [weak window] in window?.close() })
        )
        if #available(macOS 13.0, *) { hostingView.sizingOptions = [] }
        window.contentView = hostingView
        window.setContentSize(NSSize(width: side, height: side))  // 콘텐츠 = 정사각형
        window.orderFront(nil)
        timerPresentationWindows[entry.id] = window

        // entry.id(값 타입 UUID)만 캡처 — entry 전체를 strong 캡처하면
        // 타이머가 제거된 뒤에도 observer가 entry를 살려두는 메모리 누수 발생
        let entryId = entry.id
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { [weak self] _ in
            self?.timerPresentationWindows.removeValue(forKey: entryId)
        }
    }

    // MARK: - Teleprompter
    func openTeleprompter(with text: String) {
        closeTeleprompter()
        let sf = ScreenMap.mainFrame()
        let w: CGFloat = 600, h: CGFloat = 400
        let frame = NSRect(x: (sf.width - w) / 2, y: sf.height - h - 80, width: w, height: h)
        let panel = FloatingPanel.make(frame: frame)
        FloatingPanel.setHiddenFromSharing(hidesFromSharing, on: panel)
        panel.alphaValue = 0.88
        panel.minSize = NSSize(width: 400, height: 250)
        panel.contentView = NSHostingView(rootView:
            TeleprompterView(initialText: text, onClose: { [weak self] in
                // SwiftUI 버튼 액션 → 동기 close 시 NSPanel 즉시 해제 → CRASH
                DispatchQueue.main.async { self?.closeTeleprompter() }
            })
        )
        panel.orderFront(nil)
        teleprompterPanel = panel
    }

    private func closeTeleprompter() {
        let panel = teleprompterPanel
        teleprompterPanel = nil
        // contentView = nil 동기 실행 후 close 지연
        panel?.contentView = nil
        DispatchQueue.main.async { panel?.close() }
    }
}
