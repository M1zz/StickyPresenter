import AppIntents
import AppKit
import CoreSpotlight

// MARK: - App Shortcuts (단축어 · Spotlight · Siri)
// 메뉴 막대 단축키(⌘⌃)와 같은 동작을 단축어 앱에서도 부른다.
// 발표 준비 단축어("Keynote 열기 → 15분 타이머 시작") 처럼 다른 동작과 엮을 수 있는 게 핵심이다.
//
// 동작은 메뉴·단축키가 부르는 것과 **같은 함수**를 부른다 — 단축어만 다르게 움직이지 않도록.
// 메뉴 막대 앱이라 꺼져 있으면 켜야 하므로 모두 openAppWhenRun = true.
// 다만 글을 받아 노트를 붙이는 일 · 남은 시간을 묻는 일은 앞으로 나오지 않고 대답만 한다(발표 화면을 가리지 않게).
// 문구 번역: 제목은 Localizable.strings, 호출 문장은 AppShortcuts.strings.

struct StartTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "intent.timer.title"
    static var description = IntentDescription("intent.timer.description")
    static var openAppWhenRun = true

    @Parameter(title: "intent.timer.minutes", description: "intent.timer.minutes.description",
               default: 5, inclusiveRange: (1, 600))
    var minutes: Int

    static var parameterSummary: some ParameterSummary {
        Summary("intent.timer.summary \(\.$minutes)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        guard Gate.open(.shortcuts) else { throw ShortcutsLocked() }
        let seconds = TimeInterval(minutes * 60)
        let manager = NoteManager.shared
        manager.openTimerList()
        let entry = TimerEntry(name: shortTimeLabel(seconds), targetSeconds: seconds)
        entry.setRunning(true)
        manager.timerListManager.add(entry)
        PomodoroInputTip.record(isPomodoro: false)
        return .result()
    }
}

struct StartPomodoroIntent: AppIntent {
    static var title: LocalizedStringResource = "intent.pomodoro.title"
    static var description = IntentDescription("intent.pomodoro.description")
    static var openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        guard Gate.open(.shortcuts) else { throw ShortcutsLocked() }
        NoteManager.shared.startPomodoro()
        return .result()
    }
}

struct NewStickyNoteIntent: AppIntent {
    static var title: LocalizedStringResource = "intent.note.title"
    static var description = IntentDescription("intent.note.description")
    static var openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        guard Gate.open(.shortcuts) else { throw ShortcutsLocked() }
        NoteManager.shared.addNoteAtRandomPosition()
        return .result()
    }
}

/// "StickyPresenter에 노트 추가" — Siri 가 "노트에 뭐라고 적을까요?" 묻고, 받은 글로 노트를 붙인다.
/// 다른 앱 · 단축어가 만든 글(회의 메모 · 대본 한 줄)도 그대로 받는다. 붙인 노트를 돌려준다.
/// 단축어로 하는 일이라 Pro, 노트 수 한도도 메뉴에서 붙일 때와 같다(막히면 Mac 에 페이월).
struct AddNoteIntent: AppIntent {
    static var title: LocalizedStringResource = "intent.addNote.title"
    static var description = IntentDescription("intent.addNote.description")
    static var openAppWhenRun = false

    @Parameter(title: "intent.addNote.body", inputOptions: String.IntentInputOptions(multiline: true),
               requestValueDialog: IntentDialog("intent.addNote.prompt"))
    var body: String

    static var parameterSummary: some ParameterSummary {
        Summary("intent.addNote.summary \(\.$body)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<NoteEntity> & ProvidesDialog {
        guard Gate.open(.shortcuts) else { throw ShortcutsLocked() }
        let text = body.trimmingCharacters(in: .whitespacesAndNewlines)
        let manager = NoteManager.shared
        let before = manager.notes.count
        manager.addNoteAtRandomPosition(text: text)
        guard manager.notes.count > before, let note = manager.notes.last else { throw NoteLimitReached() }
        return .result(value: NoteEntity(id: note.id, text: note.text), dialog: "intent.addNote.done")
    }
}

/// 무료 노트 수에 닿아 붙이지 못했다. Mac 에는 페이월이 떠 있다.
struct NoteLimitReached: Error, CustomLocalizedStringResourceConvertible {
    var localizedStringResource: LocalizedStringResource { "plan.notes.dialog" }
}

/// "StickyPresenter 남은 시간?" — 돌고 있는 타이머의 남은 시간을 말하고 초로 돌려준다(다음 동작에 숫자로 넘어간다).
/// 돌고 있는 것이 없으면 멈춘 타이머 중 끝나지 않은 첫 것. 보는 일이라 잠그지 않는다.
struct RemainingTimeIntent: AppIntent {
    static var title: LocalizedStringResource = "intent.remaining.title"
    static var description = IntentDescription("intent.remaining.description")
    static var openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Int> & ProvidesDialog {
        let entries = NoteManager.shared.timerListManager.entries
        guard let entry = entries.first(where: \.isRunning) ?? entries.first(where: { !$0.isFinished }) else {
            return .result(value: 0, dialog: "intent.remaining.none")
        }
        let seconds = Int(entry.remaining.rounded(.up))
        let left = RemainingText.spoken(seconds)
        let name = entry.displayName.isEmpty ? shortTimeLabel(entry.targetSeconds) : entry.displayName
        let dialog: LocalizedStringResource = entry.isRunning
            ? "intent.remaining.running \(name) \(left)"
            : "intent.remaining.paused \(name) \(left)"
        return .result(value: seconds, dialog: IntentDialog(dialog))
    }
}

struct ShowTimersIntent: AppIntent {
    static var title: LocalizedStringResource = "intent.timers.title"
    static var description = IntentDescription("intent.timers.description")
    static var openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        NoteManager.shared.openTimerList()
        return .result()
    }
}

/// 단축어 · Siri 로 시작하기는 Pro 에서 열린다. 막히면 Mac 에 Pro 페이월을 띄우고(앱이 열리므로)
/// 단축어 · Siri 에는 한 줄로 알린다 — 시작하지 못했으니 단축어의 다음 동작도 멈춘다.
/// 타이머 보기 · 노트 열기는 이미 있는 것을 보는 일이라 잠그지 않는다.
struct ShortcutsLocked: Error, CustomLocalizedStringResourceConvertible {
    var localizedStringResource: LocalizedStringResource { "plan.shortcuts.dialog" }
}

// MARK: - 스티키 노트 (Siri · Spotlight)
// 화면에 붙인 노트를 Siri · Spotlight 가 글로 찾는다. 누르면 그 노트가 맨 앞으로 온다.
// 읽기는 저장 파일(notes.json)을 바로 읽는다 — 저장할 때마다 다시 색인하므로 늘 같은 내용이다.
// 색인(IndexedEntity)은 macOS 15 부터라 그 부분만 나눠 둔다.

struct NoteEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "entity.note.type")
    static let defaultQuery = NoteQuery()

    let id: UUID
    let text: String

    var displayRepresentation: DisplayRepresentation {
        let firstLine = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? text
        return DisplayRepresentation(title: "\(String(firstLine.prefix(60)))")
    }
}

@available(macOS 15.0, *)
extension NoteEntity: IndexedEntity {
    var attributeSet: CSSearchableItemAttributeSet {
        let set = defaultAttributeSet
        set.textContent = text
        return set
    }
}

struct NoteQuery: EntityStringQuery {
    func entities(for identifiers: [UUID]) async throws -> [NoteEntity] {
        let wanted = Set(identifiers)
        return NoteLibrary.all().filter { wanted.contains($0.id) }
    }

    /// 노트 글에서 찾는다(대소문자 · 악센트 무시).
    func entities(matching string: String) async throws -> [NoteEntity] {
        let query = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return [] }
        return NoteLibrary.all().filter { $0.text.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
    }

    func suggestedEntities() async throws -> [NoteEntity] {
        NoteLibrary.all()
    }
}

/// 노트를 맨 앞으로 가져온다. Spotlight · Siri 결과를 누르면 여기로 온다.
struct OpenNoteIntent: OpenIntent {
    static var title: LocalizedStringResource = "intent.openNote.title"
    static var description = IntentDescription("intent.openNote.description")

    @Parameter(title: "intent.openNote.note", description: "intent.openNote.note.description")
    var target: NoteEntity

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        let manager = NoteManager.shared
        if let note = manager.notes.first(where: { $0.id == target.id }) {
            manager.showNote(note)
            note.panel?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
        return .result()
    }
}

enum NoteLibrary {
    /// 글이 있는 노트만. 닫은 노트(되살리기 목록)는 넣지 않는다.
    static func all() -> [NoteEntity] {
        guard case .loaded(let archive) = NoteFileStore.default.load() else { return [] }
        return entities(archive.notes)
    }

    static func entities(_ records: [NoteRecord]) -> [NoteEntity] {
        records
            .filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .map { NoteEntity(id: $0.id, text: $0.text) }
    }

    /// 저장할 때마다 부른다. 지운 노트가 남지 않게 통째로 다시 싣는다.
    static func reindex(_ records: [NoteRecord]) {
        guard #available(macOS 15.0, *) else { return }
        let notes = entities(records)
        Task {
            let index = CSSearchableIndex.default()
            try? await index.deleteAppEntities(ofType: NoteEntity.self)
            try? await index.indexAppEntities(notes)
        }
    }
}

struct StickyPresenterShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartTimerIntent(),
            phrases: [
                "Start a timer in \(.applicationName)",
                "Start a \(.applicationName) timer",
            ],
            shortTitle: "intent.timer.short",
            systemImageName: "timer"
        )
        AppShortcut(
            intent: StartPomodoroIntent(),
            phrases: [
                "Start a Pomodoro in \(.applicationName)",
                "Start focusing with \(.applicationName)",
            ],
            shortTitle: "intent.pomodoro.short",
            systemImageName: "arrow.triangle.2.circlepath"
        )
        AppShortcut(
            intent: NewStickyNoteIntent(),
            phrases: [
                "New sticky note in \(.applicationName)",
            ],
            shortTitle: "intent.note.short",
            systemImageName: "note.text.badge.plus"
        )
        AppShortcut(
            intent: AddNoteIntent(),
            phrases: [
                "Add a note in \(.applicationName)",
                "Write a note in \(.applicationName)",
                "Note something down in \(.applicationName)",
            ],
            shortTitle: "intent.addNote.short",
            systemImageName: "note.text"
        )
        AppShortcut(
            intent: RemainingTimeIntent(),
            phrases: [
                "How much time is left in \(.applicationName)",
                "Time left in \(.applicationName)",
            ],
            shortTitle: "intent.remaining.short",
            systemImageName: "hourglass"
        )
        AppShortcut(
            intent: ShowTimersIntent(),
            phrases: [
                "Show timers in \(.applicationName)",
            ],
            shortTitle: "intent.timers.short",
            systemImageName: "list.bullet"
        )
    }
}
