import Foundation

// MARK: - Seed data (data/*.json)

public struct ProtocolStep: Codable, Hashable { public let action: String; public let duration_seconds: Int }
public struct EvidenceInfo: Codable, Hashable { public let grade: String; public let related_source_ids: [String]; public let note: String }

public struct PracticeProtocol: Codable, Hashable, Identifiable {
    public let id: String
    public let name_en: String
    public let name_ko: String
    public let target_skill_ids: [String]
    public let trigger_description: String
    public let steps: [ProtocolStep]
    public let estimated_seconds: Int
    public let evaluation: String
    public let evidence: EvidenceInfo
    public let parameter_status: String
    public let review_days: [Int]
    public let fallback_protocol_id: String?
    public let stop_if_pain: Bool
    public let require_comfort_confirmation: Bool
    public let camera_required: Bool
}

public struct ProtocolFile: Codable { public let schema_version: Int; public let status: String; public let protocols: [PracticeProtocol] }
public struct SkillDef: Codable, Hashable, Identifiable { public let id: String; public let name_ko: String; public let metric: String; public let moonlight_movements: [String]; public let initial_state: String }
public struct SkillFile: Codable { public let schema_version: Int; public let status: String; public let skills: [SkillDef] }

/// How each protocol is realised by the app. Spec §9 Phase 2: never show a protocol as executed
/// if it isn't implemented. "guided" = the app runs the steps with MIDI evaluation;
/// "textOnly" = instructions only, no automatic evaluation.
public enum ProtocolSupport: String, Codable { case guided, guidedNeedsVerifiedVariant, textOnly }

public enum ProtocolCatalog {
    public static let support: [String: (ProtocolSupport, String)] = [
        "P01": (.guided, "템포를 낮춰 Tempo/Wait로 실행"),
        "P02": (.guided, "오류 지점 앞뒤 2~4음 구간을 자동 선택"),
        "P03": (.guided, "인접 악구/연결 구간 순서로 실행"),
        "P04": (.guided, "뒤쪽 구간부터 역순으로 연결"),
        "P05": (.guidedNeedsVerifiedVariant, "리듬 변형 생성 가능, 운지 검증 전에는 '변형' 표시 후 원곡 재평가 필수"),
        "P06": (.guided, "2~4음 짧은 구간, 편안함 확인 후에만 실행"),
        "P07": (.guided, "안정 템포 ±소폭 교차, 편안함 확인 필수"),
        "P08": (.guided, "손별 Exercise (모호한 손 배정 음은 제외)"),
        "P09": (.guided, "핵심 동시음 그룹 → 양손 느리게"),
        "P10": (.guidedNeedsVerifiedVariant, "화음 묶음 변형: 검증된 손 위치 데이터가 없으면 비활성"),
        "P11": (.guided, "악센트 위치 안내(텍스트) + 정속 재평가; 악센트 자체는 velocity로 참고만"),
        "P12": (.guidedNeedsVerifiedVariant, "검증된 유사 음형이 있을 때만"),
        "P13": (.guided, "두 과제를 번갈아 배치"),
        "P14": (.guided, "복습 예정 악구를 힌트 없이"),
        "P15": (.guided, "반복 오류 위치 2~4음 + 앞뒤"),
        "P16": (.guided, "전체 → 취약 구간 → 전체"),
        "P17": (.guided, "손별 velocity 비교(성부 검증 악구만)"),
        "P18": (.guided, "key duration 비교 (페달 상태 함께 표시)"),
        "P19": (.textOnly, "페달 CC 지원 실물 확인 전: 안내와 기록만"),
        "P20": (.guided, "건반 가이드 켜기 → 끄기 → 평가"),
        "P21": (.guided, "동일 조건 힌트 없이 Assessment"),
        "P22": (.guidedNeedsVerifiedVariant, "검증된 유사 음형 필요"),
        "P23": (.textOnly, "머릿속 연습 안내(채점 없음)"),
        "P24": (.guided, "MIDI 시범 재생 → 따라치기 (영상 없음)"),
        "P25": (.guided, "자유 연주, 채점 없음"),
    ]

    public static func loadBundled() throws -> [PracticeProtocol] {
        try JSONDecoder().decode(ProtocolFile.self, from: ScoreLibrary.bundledData("practice_protocols")).protocols
    }
    public static func loadSkills() throws -> [SkillDef] {
        try JSONDecoder().decode(SkillFile.self, from: ScoreLibrary.bundledData("skills")).skills
    }
}

// MARK: - Learner state

public enum MasteryStage: Int, Codable, CaseIterable, Comparable {
    case unlearned = 0, patternAcquired, slowStable, speedBuilding, connected, targetTempo, longTerm
    public static func < (a: MasteryStage, b: MasteryStage) -> Bool { a.rawValue < b.rawValue }
    public var labelKo: String {
        ["미학습", "음형 습득", "느린 안정", "속도 향상", "연결", "목표 템포", "장기 숙련"][rawValue]
    }
}

public enum Comfort: String, Codable { case comfortable, tense, fatigued, pain, noResponse }

public struct AttemptSummary: Codable, Hashable {
    public var date: Date
    public var phraseID: String
    public var protocolID: String?
    public var mode: PracticeMode
    public var hand: HandSelection
    public var qpm: Double
    public var f1: Double?
    public var rhythmInTolerance: Double?
    public var extraNotes: Int
    public var stopped: Bool
    public var assistance: Int        // 0 none, 1 keyboard guide, 2 wait/hints
    public var comfort: Comfort?
    public var confidenceLow: Bool
    public var worstGroup: Int?
    public var handSyncMs: Double?
    public var variant: String

    public init(date: Date, phraseID: String, protocolID: String? = nil, mode: PracticeMode, hand: HandSelection, qpm: Double,
                f1: Double?, rhythmInTolerance: Double?, extraNotes: Int = 0, stopped: Bool = false, assistance: Int = 0,
                comfort: Comfort? = nil, confidenceLow: Bool = false, worstGroup: Int? = nil, handSyncMs: Double? = nil, variant: String = "original") {
        self.date = date; self.phraseID = phraseID; self.protocolID = protocolID; self.mode = mode; self.hand = hand; self.qpm = qpm
        self.f1 = f1; self.rhythmInTolerance = rhythmInTolerance; self.extraNotes = extraNotes; self.stopped = stopped
        self.assistance = assistance; self.comfort = comfort; self.confidenceLow = confidenceLow; self.worstGroup = worstGroup
        self.handSyncMs = handSyncMs; self.variant = variant
    }

    /// Initial "stable success" hypothesis (spec §6, grade D): F1 ≥ 0.97 and rhythm ≥ 0.90,
    /// no stop/extra notes, no reported discomfort.
    public var isCleanSuccess: Bool {
        guard let f = f1, f >= Thresholds.stableF1, !stopped, extraNotes == 0, !confidenceLow else { return false }
        if mode == .tempo || mode == .assessment { guard let r = rhythmInTolerance, r >= Thresholds.stableRhythm else { return false } }
        if let c = comfort, c != .comfortable { return false }
        return true
    }
}

public enum PracticeMode: String, Codable, CaseIterable { case wait, tempo, free, assessment
    public var labelKo: String { ["wait": "따라치기", "tempo": "템포", "free": "자유", "assessment": "평가"][rawValue]! }
}

/// Every threshold here is a product hypothesis (grade D) — adjustable, not validated optima.
public enum Thresholds {
    public static var stableF1 = 0.97
    public static var stableRhythm = 0.90
    public static var slowDownF1 = 0.90
    public static var rhythmRule = 0.85
    public static var tempoUpRange = 0.02...0.05
    public static var tempoDownRange = 0.05...0.10
    public static var sameProtocolFailLimit = 3
    public static var noImprovementSeconds: TimeInterval = 120
    public static var reviewIntervals = [1, 3, 7, 14]
}

public struct PhraseState: Codable, Hashable {
    public var phraseID: String
    public var stage: MasteryStage = .unlearned
    public var lastQPM: Double?
    public var stableQPM: Double?
    public var provisionalQPM: Double?
    public var assistance: Int = 2
    public var recentErrors: [Int] = []
    public var firstStableDate: Date?
    public var reviewIndex: Int = 0
    public var reviewDue: Date?
    public var retention: String = "unknown"   // unknown | retained | lapsed | stale
    public var updatedAt: Date?
    public var history: [AttemptSummary] = []
    public var consecutiveCleanAtCurrentTempo = 0
    public var protocolFailures: [String: Int] = [:]
    public init(phraseID: String) { self.phraseID = phraseID }
}

public struct SkillEvidence: Codable, Hashable {
    public var skillID: String
    public var benchmarkID: String
    public var evidenceCount: Int = 0
    public var stableTempo: Double?
    public var provisionalTempo: Double?
    public var lastMeasured: Date?
    public var confidence: Double = 0
    public init(skillID: String, benchmarkID: String) { self.skillID = skillID; self.benchmarkID = benchmarkID }
}

// MARK: - Prescription rules (spec §6 우선 적용 규칙)

public enum Prescription: Equatable {
    case stopForPain
    case restAndStopSpeedWork
    case withholdJudgment(reason: String)
    case shortDiagnostic
    case slowDown(newQPM: Double, protocolID: String)       // P01
    case chunk(protocolID: String)                           // P02/P15
    case handsSeparate(protocolID: String)                   // P08/P09
    case rhythmWork(protocolID: String)                      // P05/P11
    case chain(protocolID: String)                           // P03/P04
    case speedPlateau(protocolID: String, needsComfortCheck: Bool) // P06/P07
    case voicing(protocolID: String)                         // P17
    case review(protocolID: String)                          // P14/P21
    case tempoUp(newQPM: Double)
    case switchMethod(from: String?, to: String, reason: String)
    case repeatSame

    public var protocolID: String? {
        switch self {
        case .slowDown(_, let p), .chunk(let p), .handsSeparate(let p), .rhythmWork(let p), .chain(let p),
             .speedPlateau(let p, _), .voicing(let p), .review(let p): return p
        case .switchMethod(_, let to, _): return to
        default: return nil
        }
    }
}

public struct RuleContext {
    public var attempt: AttemptSummary
    public var state: PhraseState
    public var handsSeparateRecentlyOK: Bool = false
    public var connectionFailed: Bool = false
    public var isConnectionPhrase: Bool = false
    public var targetQPM: Double?
    public var reviewDue: Bool = false
    public var voicingVerified: Bool = false
    public var userConfirmedComfortable: Bool = false
    public var secondsWithoutImprovement: TimeInterval = 0
    public init(attempt: AttemptSummary, state: PhraseState) { self.attempt = attempt; self.state = state }
}

public enum RuleEngine {
    static let fallback: [String: String] = ["P01": "P02", "P02": "P15", "P15": "P02", "P05": "P15", "P08": "P02", "P09": "P08",
                                             "P03": "P04", "P04": "P02", "P06": "P01", "P07": "P06", "P11": "P05", "P17": "P08", "P14": "P21"]

    /// Applies the first matching rule in priority order; safety first.
    public static func prescribe(_ c: RuleContext) -> Prescription {
        let a = c.attempt
        if a.comfort == .pain { return .stopForPain }
        if a.comfort == .fatigued || a.comfort == .tense { return .restAndStopSpeedWork }
        if c.connectionFailed { return .withholdJudgment(reason: "연결이 끊겨 이번 시도는 평가하지 않습니다.") }
        if a.confidenceLow { return .withholdJudgment(reason: "연주와 악보를 정확히 맞추지 못했습니다. 구간을 다시 지정해 보세요.") }
        if a.mode == .free { return .repeatSame }
        if c.state.history.count < 1 && a.f1 == nil { return .shortDiagnostic }

        // repeated failure of the same protocol → switch method (spec: 3회 같은 처방 실패 또는 2분 무개선)
        if let pid = a.protocolID, !a.isCleanSuccess {
            let fails = (c.state.protocolFailures[pid] ?? 0) + 1
            if fails >= Thresholds.sameProtocolFailLimit || c.secondsWithoutImprovement >= Thresholds.noImprovementSeconds {
                let to = fallback[pid] ?? "P02"
                return .switchMethod(from: pid, to: to, reason: fails >= Thresholds.sameProtocolFailLimit ? "같은 방법으로 \(fails)회 시도" : "2분 이상 개선 없음")
            }
        }
        if a.isCleanSuccess {
            if c.state.consecutiveCleanAtCurrentTempo + 1 >= 2 {
                let up = a.qpm * (1 + Thresholds.tempoUpRange.lowerBound + 0.01)
                let capped = c.targetQPM.map { min($0, up) } ?? up
                if let t = c.targetQPM, a.qpm >= t { return c.reviewDue ? .review(protocolID: "P21") : .repeatSame }
                // tempo increases on fast material only when the user said it's comfortable
                if a.qpm >= (c.targetQPM ?? .infinity) * 0.8 && !c.userConfirmedComfortable {
                    return .speedPlateau(protocolID: "P07", needsComfortCheck: true)
                }
                return .tempoUp(newQPM: capped)
            }
            return .repeatSame
        }
        if c.reviewDue && a.f1 == nil { return .review(protocolID: "P14") }
        if let f = a.f1, f < Thresholds.slowDownF1 {
            if a.hand == .both && c.handsSeparateRecentlyOK { return .handsSeparate(protocolID: "P09") }
            if a.hand == .both && a.mode != .wait { return .handsSeparate(protocolID: "P08") }
            if c.isConnectionPhrase { return .chain(protocolID: "P03") }
            if a.worstGroup != nil || recurringErrorLocation(c.state) { return .chunk(protocolID: "P15") }
            let down = a.qpm * (1 - Thresholds.tempoDownRange.lowerBound - 0.02)
            return .slowDown(newQPM: down, protocolID: "P01")
        }
        if let f = a.f1, f >= Thresholds.slowDownF1, let r = a.rhythmInTolerance, r < Thresholds.rhythmRule {
            if recurringErrorLocation(c.state) { return .chunk(protocolID: "P15") }
            return .rhythmWork(protocolID: "P05")
        }
        if c.isConnectionPhrase { return .chain(protocolID: "P04") }
        if let t = c.targetQPM, a.qpm < t, c.state.history.suffix(4).allSatisfy({ abs($0.qpm - a.qpm) < 0.5 }) && c.state.history.count >= 4 {
            return .speedPlateau(protocolID: "P06", needsComfortCheck: true)
        }
        if c.voicingVerified { return .voicing(protocolID: "P17") }
        return .repeatSame
    }

    static func recurringErrorLocation(_ s: PhraseState) -> Bool {
        let locs = s.history.suffix(3).compactMap(\.worstGroup)
        guard locs.count >= 2 else { return false }
        return Set(locs).count < locs.count
    }
}

// MARK: - State updates, mastery and spaced review

public enum MasteryEngine {
    /// Same-day success never grants long-term mastery; retention requires a later hint-free check.
    public static func record(_ a: AttemptSummary, into s: inout PhraseState, now: Date, calendar: Calendar = .current,
                              target: Double? = nil, prescription: Prescription? = nil) {
        s.history.append(a)
        if s.history.count > 60 { s.history.removeFirst(s.history.count - 60) }
        s.updatedAt = now
        guard a.mode != .free, !a.confidenceLow else { return }
        s.lastQPM = a.qpm
        if let pid = a.protocolID { if a.isCleanSuccess { s.protocolFailures[pid] = 0 } else { s.protocolFailures[pid, default: 0] += 1 } }
        if a.isCleanSuccess {
            if let last = s.history.dropLast().last, last.isCleanSuccess, abs(last.qpm - a.qpm) < 0.01 { s.consecutiveCleanAtCurrentTempo += 1 } else { s.consecutiveCleanAtCurrentTempo = 1 }
            s.assistance = min(s.assistance, a.assistance)
            if s.stage < .patternAcquired { s.stage = .patternAcquired }
            if s.consecutiveCleanAtCurrentTempo >= 2 {
                s.provisionalQPM = max(s.provisionalQPM ?? 0, a.qpm)
                if s.stage < .slowStable { s.stage = .slowStable }
                if s.firstStableDate == nil {
                    s.firstStableDate = now
                    s.reviewIndex = 0
                    s.reviewDue = calendar.date(byAdding: .day, value: Thresholds.reviewIntervals[0], to: calendar.startOfDay(for: now))
                }
                if let t = target, a.qpm >= t, a.assistance == 0 { if s.stage < .targetTempo { s.stage = .targetTempo } }
                else if a.qpm > (s.stableQPM ?? 0), s.stage == .slowStable { s.stage = .speedBuilding }
            }
            // retention check: hint-free success on a later day than the first stable success
            if let first = s.firstStableDate, !calendar.isDate(first, inSameDayAs: now), a.assistance == 0 {
                s.retention = "retained"
                s.stableQPM = max(s.stableQPM ?? 0, a.qpm)    // stable speed = reproduced on a later day
                s.reviewIndex = min(s.reviewIndex + 1, Thresholds.reviewIntervals.count - 1)
                s.reviewDue = calendar.date(byAdding: .day, value: Thresholds.reviewIntervals[s.reviewIndex], to: calendar.startOfDay(for: now))
                let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: first), to: calendar.startOfDay(for: now)).day ?? 0
                if days >= 7 && s.stage >= .targetTempo { s.stage = .longTerm }
            }
        } else {
            s.consecutiveCleanAtCurrentTempo = 0
            if let f = a.f1 { s.recentErrors.append(Int(((1 - f) * 100).rounded())) }
            if s.recentErrors.count > 10 { s.recentErrors.removeFirst() }
            if s.firstStableDate != nil, let due = s.reviewDue, now >= due, a.assistance == 0 {
                s.retention = "lapsed"
                s.reviewIndex = 0
                s.reviewDue = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))
            }
        }
    }

    /// After a long break: keep mastery but mark stale (no deletion, no guilt).
    public static func markStaleIfNeeded(_ s: inout PhraseState, now: Date, calendar: Calendar = .current, staleDays: Int = 21) {
        guard let u = s.updatedAt, let d = calendar.dateComponents([.day], from: u, to: now).day, d >= staleDays else { return }
        if s.stage > .unlearned { s.retention = "stale" }
    }

    public static func isDue(_ s: PhraseState, now: Date) -> Bool { s.reviewDue.map { now >= $0 } ?? false }
}

// MARK: - Daily planner (spec §6)

public struct TimeBudget: Codable, Hashable {
    public let review: Int, technique: Int, music: Int, free: Int  // seconds
    public var total: Int { review + technique + music + free }

    /// Initial allocations from the spec (grade D, adjustable).
    public static func forMinutes(_ m: Int) -> TimeBudget {
        switch m {
        case ..<10: return TimeBudget(review: 60, technique: 60, music: 120, free: 60)
        case 10..<25: return TimeBudget(review: 120, technique: 240, music: 420, free: 120)
        case 25..<45: return TimeBudget(review: 240, technique: 480, music: 780, free: 300)
        default: return TimeBudget(review: 480, technique: 900, music: 1620, free: 600)
        }
    }
}

public enum TaskSlot: String, Codable { case review, technique, music, free }

public struct LessonTask: Codable, Hashable, Identifiable {
    public var id: String
    public var slot: TaskSlot
    public var phraseID: String?
    public var protocolID: String
    public var hand: HandSelection
    public var mode: PracticeMode
    public var seconds: Int
    public var reason: String
    public var qpm: Double?
    public var isNew: Bool
    public var state: String = "pending"   // pending | done | skipped
}

public struct LessonPlan: Codable, Hashable {
    public var id: String
    public var localDay: String
    public var minutes: Int
    public var tasks: [LessonTask]
    public var restSuggested: Bool
    public var message: String
    public var resumePointer: Int = 0
    public var totalSeconds: Int { tasks.reduce(0) { $0 + $1.seconds } }
}

public struct PlannerInput {
    public var minutes: Int
    public var now: Date
    public var localDay: String
    public var phrases: [Phrase]                       // eligible (verified) phrases across movements
    public var states: [String: PhraseState]
    public var reportedPain: Bool = false
    public var fatigue: Bool = false
    public var skippedRecently: Set<String> = []
    public var preferredMovement: String? = nil
    public var weights = (review: 0.30, goal: 0.30, bottleneck: 0.25, preference: 0.15)
    public init(minutes: Int, now: Date, localDay: String, phrases: [Phrase], states: [String: PhraseState]) {
        self.minutes = minutes; self.now = now; self.localDay = localDay; self.phrases = phrases; self.states = states
    }
}

public enum LessonPlanner {
    static func movement(of p: Phrase) -> String { String(p.scoreID.last ?? "0") }

    public static func priority(_ p: Phrase, _ s: PhraseState?, _ inp: PlannerInput) -> Double {
        let due: Double = s.map { MasteryEngine.isDue($0, now: inp.now) ? 1 : 0 } ?? 0
        let mv = movement(of: p)
        // goal relevance: II is the main learning target early, III technique daily, I correction cycle
        let goal: Double = mv == "2" ? 1.0 : (mv == "3" ? 0.7 : 0.5)
        let bottleneck: Double = {
            guard let s = s, let last = s.history.last, let f = last.f1 else { return 0.5 } // unknown → neutral
            return min(1, max(0, 1 - f) * 4)
        }()
        let pref: Double = inp.preferredMovement == mv ? 1 : 0.5
        let rep = inp.skippedRecently.contains(p.id) ? 0.3 : 0
        let fatigue = inp.fatigue && mv == "3" ? 0.5 : 0
        return inp.weights.review * due + inp.weights.goal * goal + inp.weights.bottleneck * bottleneck + inp.weights.preference * pref - fatigue - rep
    }

    public static func plan(_ inp: PlannerInput) -> LessonPlan {
        let pid = "plan-\(inp.localDay)-\(inp.minutes)"
        if inp.reportedPain {
            return LessonPlan(id: pid, localDay: inp.localDay, minutes: inp.minutes, tasks: [
                LessonTask(id: "\(pid)-listen", slot: .free, phraseID: nil, protocolID: "P25", hand: .both, mode: .free,
                           seconds: min(inp.minutes * 60, 300), reason: "통증이 보고되어 연습 대신 휴식과 감상을 권합니다.", qpm: nil, isNew: false)
            ], restSuggested: true, message: "오늘은 쉬어 가요. 통증이 계속되면 연습을 멈추고 전문가와 상의하세요.")
        }
        let budget = TimeBudget.forMinutes(inp.minutes)
        let eligible = inp.phrases.filter { $0.isLessonEligible && $0.kind == "music" }
        var tasks: [LessonTask] = []
        var used = Set<String>()
        var newCount = 0
        let maxNew = inp.minutes >= 15 ? 2 : 1

        func add(_ slot: TaskSlot, _ p: Phrase?, _ proto: String, _ hand: HandSelection, _ mode: PracticeMode, _ sec: Int, _ why: String) {
            guard sec > 0 else { return }
            // mvt I is already familiar to the user (correction cycle), diagnostics are not new material
            let isNew = slot != .review && (p.map { (inp.states[$0.id]?.stage ?? .unlearned) == .unlearned && movement(of: $0) != "1" } ?? false)
            if isNew { newCount += 1 }
            if let p = p { used.insert(p.id) }
            tasks.append(LessonTask(id: "\(pid)-\(tasks.count)", slot: slot, phraseID: p?.id, protocolID: proto, hand: hand, mode: mode,
                                    seconds: sec, reason: why, qpm: p.flatMap { inp.states[$0.id]?.lastQPM }, isNew: isNew))
        }
        // 1) review: due phrases first
        let due = eligible.filter { inp.states[$0.id].map { MasteryEngine.isDue($0, now: inp.now) } ?? false }
            .sorted { (inp.states[$0.id]?.reviewDue ?? .distantFuture) < (inp.states[$1.id]?.reviewDue ?? .distantFuture) }
        if let r = due.first {
            add(.review, r, "P14", .both, .assessment, budget.review, "복습 예정일이 된 악구를 힌트 없이 확인합니다.")
        } else if let practiced = eligible.filter({ (inp.states[$0.id]?.stage ?? .unlearned) > .unlearned }).max(by: { (inp.states[$0.id]?.updatedAt ?? .distantPast) < (inp.states[$1.id]?.updatedAt ?? .distantPast) }) {
            add(.review, practiced, "P14", .both, .wait, budget.review, "지난번 악구로 가볍게 몸을 풉니다.")
        } else {
            // nothing learned yet: the review slot becomes a short diagnostic on mvt I (familiar piece)
            if let d = eligible.first(where: { movement(of: $0) == "1" }) {
                add(.review, d, "P21", .both, .free, budget.review, "익숙한 1악장으로 짧게 현재 상태를 확인합니다(채점 없음).")
            }
        }
        // 2) technique: always a short accessible mvt III task unless fatigued (spec: 안전 예외)
        if !inp.fatigue {
            let iii = eligible.filter { movement(of: $0) == "3" && !used.contains($0.id) }
                .sorted { priority($0, inp.states[$0.id], inp) > priority($1, inp.states[$1.id], inp) }
            let startedIII = iii.first { (inp.states[$0.id]?.stage ?? .unlearned) > .unlearned }
            if let t = startedIII ?? iii.first(where: { _ in newCount < maxNew }) {
                add(.technique, t, (inp.states[t.id]?.stage ?? .unlearned) == .unlearned ? "P08" : "P06",
                    .right, .wait, budget.technique, "3악장 음형을 짧고 편안한 속도로 (한 손부터).")
            }
        } else {
            tasks.append(LessonTask(id: "\(pid)-rest", slot: .technique, phraseID: nil, protocolID: "P23", hand: .both, mode: .free,
                                    seconds: min(budget.technique, 120), reason: "피로가 보고되어 고속 과제 대신 휴식·머릿속 연습", qpm: nil, isNew: false))
        }
        // 3) music: mvt II new/ongoing phrase (or I correction cycle)
        let music = eligible.filter { !used.contains($0.id) && movement(of: $0) != "3" }
            .sorted { priority($0, inp.states[$0.id], inp) > priority($1, inp.states[$1.id], inp) }
        let ongoing = music.first { let st = inp.states[$0.id]?.stage ?? .unlearned; return st > .unlearned && st < .longTerm }
        let familiarI = music.first { movement(of: $0) == "1" }
        if let m = ongoing ?? music.first(where: { _ in newCount < maxNew }) ?? familiarI {
            let st = inp.states[m.id]?.stage ?? .unlearned
            let hand: HandSelection = st == .unlearned ? .right : .both
            let proto = st == .unlearned ? "P24" : (st < .slowStable ? "P01" : "P16")
            add(.music, m, proto, hand, st == .unlearned ? .wait : .tempo, budget.music,
                st == .unlearned ? "새 악구: 시범을 듣고 오른손부터 따라칩니다." : "이어서 익히는 악구를 연결합니다.")
        }
        // 4) free play (never scored)
        add(.free, nil, "P25", .both, .free, budget.free, "좋아하는 부분을 채점 없이 자유롭게.")
        // budget check: never exceed requested minutes
        var total = tasks.reduce(0) { $0 + $1.seconds }
        while total > inp.minutes * 60, let i = tasks.indices.max(by: { tasks[$0].seconds < tasks[$1].seconds }) {
            let cut = min(tasks[i].seconds - 30, total - inp.minutes * 60)
            if cut <= 0 { break }
            tasks[i].seconds -= cut; total -= cut
        }
        return LessonPlan(id: pid, localDay: inp.localDay, minutes: inp.minutes, tasks: tasks, restSuggested: inp.minutes >= 60,
                          message: inp.minutes >= 60 ? "60분 연습: 중간에 쉬는 시간을 넣어요." : "오늘도 음악과 함께")
    }
}

// MARK: - Learning-science presentation (shown to the learner)

/// Fading of guidance (P20, "scaffolding fade"): how much on-screen help a task gets.
/// 2 = keyboard guide always on, 1 = guide hidden but can be peeked (peeking counts as assisted),
/// 0 = no guide (retrieval / assessment). Retention and target-tempo credit need an unassisted attempt.
public enum HintPolicy {
    /// `learned`: the phrase has had at least one stable success before. Hints are only removed for
    /// recall once there is something to recall — a beginner always sees the keyboard.
    public static func level(stage: MasteryStage, mode: PracticeMode, protocolID: String?, learned: Bool = true) -> Int {
        guard learned else { return 2 }
        if mode == .assessment || protocolID == "P14" || protocolID == "P21" { return 0 }
        switch stage {
        case .unlearned, .patternAcquired, .slowStable: return 2
        case .speedBuilding, .connected: return 1
        default: return 0
        }
    }
    public static func labelKo(_ level: Int) -> String {
        ["힌트 없음 · 스스로 떠올리기", "힌트 줄임 · 건반 흐리게", "건반 안내"][max(0, min(2, level))]
    }
}

/// Plain-language learning principle behind each protocol. Wording is deliberately modest:
/// evidence grades come from practice_protocols.json and are not upgraded here.
public enum LearningPrinciple {
    public struct Info: Hashable { public let name: String; public let why: String }
    public static let table: [String: Info] = [
        "P01": .init(name: "정확성 먼저", why: "느린 속도에서 정확한 동작을 먼저 몸에 익힙니다."),
        "P02": .init(name: "덩어리로 나누기", why: "짧은 음형으로 나누면 한 번에 기억할 양이 줄어듭니다."),
        "P03": .init(name: "앞에서부터 잇기", why: "익힌 조각을 순서대로 이어 붙입니다."),
        "P04": .init(name: "뒤에서부터 잇기", why: "끝부분을 가장 많이 반복하게 되어 뒤가 약해지지 않습니다."),
        "P05": .init(name: "리듬 바꿔 치기", why: "리듬을 바꾸면 고르지 않은 손가락이 드러나고 고르게 다듬어집니다."),
        "P06": .init(name: "짧게 빠르게", why: "짧은 구간만 목표 속도로 쳐 봅니다. 몸이 편할 때만 합니다."),
        "P07": .init(name: "속도 오가기", why: "느린·빠른 속도를 오가며 안정적인 범위를 넓힙니다."),
        "P08": .init(name: "한 손씩", why: "한 손씩 익히면 신경 쓸 것이 줄어듭니다."),
        "P09": .init(name: "양손 맞추기", why: "동시에 누르는 지점부터 양손을 맞춥니다."),
        "P10": .init(name: "화음으로 보기", why: "펼친 음을 화음으로 묶어 손 모양을 기억합니다."),
        "P11": .init(name: "강세 옮기기", why: "강세 위치를 바꿔 치면 모든 음을 고르게 다루게 됩니다."),
        "P12": .init(name: "비슷한 음형", why: "비슷한 음형을 함께 연습해 다른 곳에도 쓸 수 있게 합니다."),
        "P13": .init(name: "섞어서 연습", why: "다른 과제를 섞으면 당장은 어렵지만 더 오래 남습니다."),
        "P14": .init(name: "간격 두고 떠올리기", why: "잊을 때쯤 힌트 없이 꺼내 보면 기억이 단단해집니다."),
        "P15": .init(name: "틀리는 곳 집중", why: "자주 틀리는 2~4음만 떼어 집중적으로 고칩니다."),
        "P16": .init(name: "전체-부분-전체", why: "고친 부분을 다시 전체 흐름 안에 넣어 봅니다."),
        "P17": .init(name: "선율 살리기", why: "선율이 반주보다 잘 들리게 손별 세기를 나눕니다."),
        "P18": .init(name: "음 끊기와 잇기", why: "레가토와 스타카토를 구분해 칩니다."),
        "P19": .init(name: "페달", why: "페달 밟는 때를 화음 바뀌는 곳에 맞춥니다."),
        "P20": .init(name: "도움 줄여 가기", why: "건반 안내를 조금씩 줄여 스스로 할 수 있게 합니다."),
        "P21": .init(name: "기억 점검", why: "며칠 뒤에도 되는지 확인해야 진짜 익힌 것입니다."),
        "P22": .init(name: "다른 곳에 써 보기", why: "익힌 기술이 다른 악구에서도 되는지 확인합니다."),
        "P23": .init(name: "머릿속 연습", why: "건반 없이 소리와 손 움직임을 떠올려 봅니다."),
        "P24": .init(name: "듣고 따라 하기", why: "먼저 들어서 목표 소리를 귀에 담습니다."),
        "P25": .init(name: "자유롭게", why: "평가 없이 즐겁게 칩니다. 꾸준함에 도움이 됩니다."),
    ]
    public static func info(_ protocolID: String?) -> Info? { protocolID.flatMap { table[$0] } }

    /// A first-ever P21 on a phrase is a baseline check, not a retention check.
    public static func info(for task: LessonTask, practicedBefore: Bool) -> Info? {
        if task.protocolID == "P21" && !practicedBefore {
            return .init(name: "출발점 확인", why: "지금 어느 정도 치는지 먼저 확인해 연습 계획의 출발점을 잡습니다.")
        }
        return info(task.protocolID)
    }
    public static func slotKo(_ t: LessonTask, practicedBefore: Bool) -> String {
        t.protocolID == "P21" && !practicedBefore ? "출발점" : slotKo(t)
    }

    public static func gradeKo(_ grade: String) -> String {
        switch grade {
        case "A": return "연구 근거 비교적 강함"
        case "B": return "일부 연구 근거"
        case "C": return "교육 현장 관행 (전문가 검토 전)"
        default: return "제품 가설"
        }
    }

    /// What counts as success for this attempt, in words, from the current thresholds.
    public static func successKo(mode: PracticeMode) -> String {
        switch mode {
        case .wait: return "시간 제한 없이 모든 음을 순서대로 누르기"
        case .tempo: return "멈추지 않고 음 \(Int(Thresholds.stableF1 * 100))% · 리듬 \(Int(Thresholds.stableRhythm * 100))% 이상"
        case .assessment: return "힌트 없이 음 \(Int(Thresholds.stableF1 * 100))% · 리듬 \(Int(Thresholds.stableRhythm * 100))% 이상"
        case .free: return "채점 없음 — 편하게 쳐 보기"
        }
    }

    public static func slotKo(_ t: LessonTask) -> String {
        switch t.slot {
        case .review: return t.protocolID == "P21" ? "점검" : "복습"
        case .technique: return "기술"
        case .music: return t.isNew ? "새로 배우기" : "이어 배우기"
        case .free: return "자유"
        }
    }
}

// MARK: - Guided lesson steps (listen → hands separately → together)

/// One visible step inside a task. Mirrors how teachers and well-made lesson apps sequence new material:
/// hear the target first (P24), then each hand (P08), then hands together (P09). Review tasks skip
/// straight to unaided recall (P14/P21).
public struct LessonStep: Hashable, Codable {
    public enum Kind: String, Codable { case listen, play }
    public let kind: Kind
    public let hand: HandSelection
    public let mode: PracticeMode
    public let titleKo: String
    public let instructionKo: String
    public init(kind: Kind, hand: HandSelection, mode: PracticeMode, titleKo: String, instructionKo: String) {
        self.kind = kind; self.hand = hand; self.mode = mode; self.titleKo = titleKo; self.instructionKo = instructionKo
    }

    public static let listen = LessonStep(kind: .listen, hand: .both, mode: .free, titleKo: "듣기",
                                          instructionKo: "먼저 어떻게 들리는지 들어 보세요.")
    public static func right(_ m: PracticeMode = .wait) -> LessonStep {
        .init(kind: .play, hand: .right, mode: m, titleKo: "오른손", instructionKo: "오른손으로 파란 R 건반을 차례대로 누르세요.")
    }
    public static func left(_ m: PracticeMode = .wait) -> LessonStep {
        .init(kind: .play, hand: .left, mode: m, titleKo: "왼손", instructionKo: "왼손으로 주황 L 건반을 차례대로 누르세요.")
    }
    public static func both(_ m: PracticeMode = .wait) -> LessonStep {
        .init(kind: .play, hand: .both, mode: m,
              titleKo: m == .assessment ? "힌트 없이" : m == .tempo ? "박자 맞춰" : "양손",
              instructionKo: m == .assessment ? "건반 안내 없이 처음부터 끝까지 쳐 보세요."
                : m == .tempo ? "카운트에 맞춰 멈추지 말고 쳐 보세요."
                : m == .free ? "편하게 쳐 보세요. 채점하지 않아요."
                : "양손으로 표시된 건반을 함께 누르세요.")
    }
}

public enum LessonStepPlanner {
    /// - learned: the phrase has had a stable success before.
    public static func steps(protocolID: String?, mode: PracticeMode, hand: HandSelection, isNew: Bool, learned: Bool) -> [LessonStep] {
        switch protocolID {
        case "P14":
            return learned ? [.both(.assessment)] : [.listen, .right(), .left(), .both()]
        case "P21":
            return learned ? [.both(.assessment)] : [.listen, .both(.wait)]   // first time: follow along to find the starting point
        case "P08": return [.listen, .right(), .left()]
        case "P09": return [.both()]
        case "P24": return [.listen, .right(), .left(), .both()]
        case "P25": return [.both(.free)]
        default: break
        }
        if !learned { return [.listen, .right(), .left(), .both()] }
        switch hand {
        case .right: return [.listen, .right(mode)]
        case .left: return [.listen, .left(mode)]
        case .both: return [.listen, .both(mode)]
        }
    }
}
