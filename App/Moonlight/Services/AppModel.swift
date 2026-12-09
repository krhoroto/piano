import Foundation
import SwiftUI
import UserNotifications
import MoonlightCore

/// Single source of truth for the UI. Domain logic lives in MoonlightCore.
@MainActor
final class AppModel: ObservableObject {
    @Published var data = AppData()
    @Published var connection = ConnectionMonitor()
    @Published var lastEvents: [MIDIEventRecord] = []          // Phase 0 diagnostics
    @Published var heldKeys = KeyStateTracker()
    @Published var scores: [String: ScoreAsset] = [:]
    /// 감상 library: Moonlight movements + Resources/Library pieces (ADR-007)
    private(set) var library = ListeningLibrary(collections: [])
    /// after a MIDI import or removal (내 파일)
    func reloadLibrary() { objectWillChange.send(); library = ListeningLibrary.load(scores: scores) }
    @Published var protocols: [PracticeProtocol] = []
    var skillNames: [String: String] = [:]      // skill id -> Korean name (skills.json)
    @Published var todayPlan: LessonPlan?
    @Published var session: PracticeSessionCoordinator?
    @Published var saveError: String?
    @Published var simulatorEnabled = false                     // virtual MIDI: never counted
    /// Whether the last evaluated attempt was saved to progress (only real piano input counts).
    @Published var lastAttemptRecorded = true
    /// A piano has been verified by an actual key press. Until then the on-screen keyboard is playable.
    var pianoConnected: Bool { connection.state == .verified }
    /// UI tests start from a clean install in a separate store and never touch real data.
    static let isUITest = ProcessInfo.processInfo.arguments.contains("-uitest")

    let midi = CoreMIDITransport()
    let audio = AudioService()
    let playback = PlaybackEngine()
    private let store: JSONStore
    private var activity = ActivityTracker()
    private var sessionStart: Date?
    private var eventSink: ((MIDIEventRecord) -> Void)?

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        store = JSONStore(url: dir.appendingPathComponent(Self.isUITest ? "Moonlight-uitest/appdata.json" : "Moonlight/appdata.json"))
        if Self.isUITest {
            data = AppData()
        } else {
            do { data = try store.load() } catch { saveError = "기록을 불러오지 못했습니다: \(error.localizedDescription)" }
        }
        connection.preferred = data.settings.preferredDevice
        for id in ["moonlight_1", "moonlight_2", "moonlight_3"] { scores[id] = try? ScoreLibrary.loadBundled(id) }
        library = ListeningLibrary.load(scores: scores)
        protocols = (try? ProtocolCatalog.loadBundled()) ?? []
        if let d = try? ScoreLibrary.bundledData("skills"), let f = try? JSONDecoder().decode(SkillFile.self, from: d) {
            skillNames = Dictionary(uniqueKeysWithValues: f.skills.map { ($0.id, $0.name_ko) })
        }
        midi.onSourcesChanged = { [weak self] found in self?.handleSources(found) }
        midi.onEvents = { [weak self] evs in self?.handle(evs) }
        midi.onError = { [weak self] msg in self?.connection.failed(msg) }
        midi.start()
        playback.sendMIDI = { [midi] b, t in midi.sendRaw(b, at: t) }
        playback.synth = { [audio] b in audio.handle(b) }
        playback.silenceMIDI = { [midi] in midi.panic(destinationName: nil) }
        playback.silenceSynth = { [audio] in audio.stop() }
        refreshPlan()
    }

    // MARK: MIDI

    private func handleSources(_ found: [MIDISourceInfo]) {
        let hadSession = connection.state == .verified
        let r = connection.scan(found)
        midi.apply(connect: r.connect, disconnect: r.disconnect)
        if found.isEmpty && hadSession {
            session?.disconnect()                      // invalidate judgment, keep partial save
            heldKeys.allNotesOff(at: CoreMIDITransport.nowNanos)
            audio.stop()
        }
    }

    private func handle(_ evs: [MIDIEventRecord]) {
        for e in evs {
            connection.received(e)
            heldKeys.apply(e)
            activity.ingest(e)
            _ = session?.handle(e)
            eventSink?(e)
        }
        lastEvents = Array((lastEvents + evs).suffix(40))
        if connection.state == .verified, data.settings.preferredDevice?.uniqueID != connection.selected?.uniqueID {
            data.settings.preferredDevice = connection.selected; persist()
        }
    }

    /// Virtual MIDI for testing without a piano. origin=.test → never counts toward progress/streak.
    func simulate(pitch: Int, on: Bool) {
        // a key still marked as held (a release that never arrived) is released first, so a new
        // strike always counts
        if on, heldKeys.held[pitch] != nil { simulate(pitch: pitch, on: false) }
        let ns = CoreMIDITransport.nowNanos
        let e = on ? MIDIEventRecord(monotonicNs: ns, type: .noteOn, pitch: UInt8(pitch), velocity: 70, origin: .test)
                   : MIDIEventRecord(monotonicNs: ns, type: .noteOff, pitch: UInt8(pitch), velocity: 0, origin: .test)
        heldKeys.apply(e); _ = session?.handle(e); lastEvents = Array((lastEvents + [e]).suffix(40))
    }

    func chooseDevice(_ s: MIDISourceInfo) { connection.choose(s); midi.rescan() }
    func foregrounded() { midi.rescan() }

    // MARK: Plans and sessions

    var allPhrases: [Phrase] {
        scores.values.flatMap(\.phrases).filter { data.settings.developerMode || $0.isLessonEligible }
    }

    func refreshPlan(minutes: Int? = nil) {
        let mins = minutes ?? data.settings.dailyMinutes
        let today = LocalDay.string(Date(), timeZone: .current)
        var inp = PlannerInput(minutes: mins, now: Date(), localDay: today, phrases: allPhrases, states: data.phraseStates)
        if let pain = data.painReportedAt, Calendar.current.isDateInToday(pain) { inp.reportedPain = true }
        todayPlan = LessonPlanner.plan(inp)
        data.plans[today] = todayPlan
    }

    func score(for phraseID: String) -> ScoreAsset? { scores.values.first { s in s.phrases.contains { $0.id == phraseID } } }
    func phrase(_ id: String) -> Phrase? { scores.values.lazy.flatMap(\.phrases).first { $0.id == id } }

    func defaultQPM(for p: Phrase, score: ScoreAsset) -> Double {
        if let q = data.phraseStates[p.id]?.lastQPM { return q }
        // conservative learning tempo (product hypothesis, D): slow enough to read and play accurately
        switch score.movement { case "I": return 80; case "II": return 72; default: return 60 }
    }

    func beginTask(_ task: LessonTask) -> PracticeSessionCoordinator? {
        guard let pid = task.phraseID, let p = phrase(pid), let s = score(for: pid) else { return nil }
        return begin(phrase: p, score: s, hand: task.hand, mode: task.mode, protocolID: task.protocolID, qpm: task.qpm)
    }

    func begin(phrase p: Phrase, score s: ScoreAsset, hand: HandSelection, mode: PracticeMode, protocolID: String?, qpm: Double? = nil) -> PracticeSessionCoordinator {
        let ex = ExerciseBuilder.build(notes: s.notes(for: p), phraseID: p.id, hand: hand, protocolID: protocolID)
        let beats = Int(s.timeSignature.split(separator: "/").first.flatMap { Int($0) } ?? 4)
        let c = PracticeSessionCoordinator(exercise: ex, mode: mode, qpm: qpm ?? defaultQPM(for: p, score: s), beatsPerBar: beats,
                                           beatUnit: s.beatUnit, protocolID: protocolID, assistance: data.settings.showKeyboardGuide ? 1 : 0,
                                           clock: SystemClock())
        c.prepare()
        session = c
        if sessionStart == nil { sessionStart = Date(); activity = ActivityTracker() }
        UIApplication.shared.isIdleTimerDisabled = true            // only during active practice
        return c
    }

    func evaluate(comfort: Comfort?) -> AttemptResult? {
        guard let c = session else { return nil }
        let pid = c.exercise.parentPhraseID
        var st = data.phraseStates[pid] ?? PhraseState(phraseID: pid)
        let r = c.evaluate(phraseState: &st, now: Date(), comfort: comfort, targetQPM: phrase(pid)?.targetTempo,
                           isConnectionPhrase: phrase(pid)?.kind == "connection")
        if comfort == .pain { data.painReportedAt = Date() }
        let hardware = c.events.contains { $0.origin == .hardware }
        lastAttemptRecorded = r.saved && hardware
        if r.saved && hardware {                                     // on-screen / virtual input never changes progress
            data.phraseStates[pid] = st
            let hw = c.events.filter { $0.origin == .hardware }
            if !hw.isEmpty { data.recordings.append(Recording(id: UUID().uuidString, date: Date(), phraseID: pid, title: pid, events: hw)) }
            if data.recordings.count > 200 { data.recordings.removeFirst(data.recordings.count - 200) }
        }
        persist()                                                    // transactional autosave after each attempt
        return r
    }

    func endSession(rating: Int? = nil) {
        UIApplication.shared.isIdleTimerDisabled = false
        audio.stop()
        guard let start = sessionStart else { session = nil; return }
        let end = Date()
        let rec = SessionRecord(id: UUID().uuidString, startUTC: start, endUTC: end,
                                localDate: LocalDay.string(start, timeZone: .current), timeZoneID: TimeZone.current.identifier,
                                activeSeconds: activity.activeSeconds, wallSeconds: end.timeIntervalSince(start), rating: rating)
        if rec.activeSeconds > 0 { data.streak.add(rec) }            // timer-only / demo / virtual input never counts
        sessionStart = nil; session = nil
        persist()
        Task { await NotificationService.reschedule(settings: data.settings.reminder, todayMet: todayMetMinimum) }
    }

    var todayMetMinimum: Bool { data.streak.logs[LocalDay.string(Date(), timeZone: .current)]?.countsAsPractice ?? false }

    /// Where 듣기 / 감상 sound goes right now.
    var playbackSink: PlaybackEngine.Sink {
        switch data.settings.demoOutput {
        case .silentVisual: return .silent
        case .pianoMIDIOut: return midi.hasDestination ? .piano : .iPad
        case .auto: return pianoConnected && midi.hasDestination ? .piano : .iPad
        case .appSynth: return .iPad
        }
    }
    var playsOnPiano: Bool { playbackSink == .piano }

    /// 듣기 for a phrase: dynamics, pedal (1st movement: with the bass), through the piano when connected.
    @discardableResult
    func playDemo(notes: [ScoreNote], hand: HandSelection, qpm: Double, movement: String = "", onFinish: @escaping () -> Void) -> Performance {
        let perf = PerformanceBuilder.phrase(notes, hand: hand, qpm: qpm, autoPedal: movement == "I")
        play(perf, onFinish: onFinish)
        return perf
    }

    /// 감상: a whole movement (repeats unfolded).
    func play(_ perf: Performance, from: Double = 0, onFinish: @escaping () -> Void) {
        let sink = playbackSink
        if sink == .iPad {
            // 듣기 is an explicit tap, so the built-in speaker is allowed here (only the metronome stays
            // silent on the speaker by default, to avoid sudden clicks).
            audio.allowSpeaker = true
            audio.demoVolume = Float(data.settings.demoVolume)
            try? audio.start()
        } else {
            audio.keepAlive()      // the piano plays; the silent engine keeps 감상 going with the screen off
        }
        playback.play(perf, sink: sink, from: from, onFinish: onFinish)
    }

    func stopPlayback() { playback.stop(); audio.stop() }

    // MARK: Persistence

    func persist() {
        do { try store.save(data); saveError = nil } catch { saveError = "저장 실패: \(error.localizedDescription) — 기록을 내보내 백업해 주세요." }
    }

    func exportData() throws -> URL {
        let d = try BackupService.export(data)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Moonlight-backup-\(LocalDay.string(Date(), timeZone: .current)).json")
        try d.write(to: url, options: .atomic)
        return url
    }

    func importData(from url: URL, overwrite: Bool) throws {
        let ok = url.startAccessingSecurityScopedResource(); defer { if ok { url.stopAccessingSecurityScopedResource() } }
        let incoming = try BackupService.decodeBundle(Data(contentsOf: url))
        data = BackupService.restore(incoming, into: data, overwrite: overwrite)
        persist(); refreshPlan()
    }

    func exportRecordingMIDI(_ r: Recording) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(r.title)-\(r.id.prefix(6)).mid")
        try SMF.write(r.events).write(to: url, options: .atomic)
        return url
    }

    func deleteAllData() {
        data = AppData(); data.onboardingDone = true; persist(); refreshPlan()
    }
}

final class SystemClock: MonotonicClock { var nowSeconds: Double { Double(CoreMIDITransport.nowNanos) / 1e9 } }

enum NotificationService {
    static let id = "moonlight.daily"

    /// Asked only after the first lesson, with context (spec §3.2).
    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func reschedule(settings: ReminderSettings, todayMet: Bool) async {
        let c = UNUserNotificationCenter.current()
        c.removePendingNotificationRequests(withIdentifiers: [id])
        guard settings.enabled else { return }
        var comps = DateComponents(); comps.hour = settings.hour; comps.minute = settings.minute
        let content = UNMutableNotificationContent()
        content.title = "Moonlight"
        content.body = "5분만 피아노 앞에 앉아 볼까요? 좋아하는 부분부터 시작해도 좋아요."
        if todayMet || settings.isQuiet(hour: settings.hour) {
            // today's minimum met → skip today's reminder; schedule from tomorrow
            let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
            var t = Calendar.current.dateComponents([.year, .month, .day], from: tomorrow); t.hour = settings.hour; t.minute = settings.minute
            if settings.isQuiet(hour: settings.hour) { return }
            try? await c.add(UNNotificationRequest(identifier: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: t, repeats: false)))
            return
        }
        try? await c.add(UNNotificationRequest(identifier: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)))
    }
}
