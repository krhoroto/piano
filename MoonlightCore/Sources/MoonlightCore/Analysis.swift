import Foundation

// MARK: - Performed notes

public struct PerformedNote: Hashable {
    public let time: Double     // seconds (monotonic, after optional calibrated latency offset)
    public let pitch: Int
    public let velocity: Int
    public var releaseTime: Double?
    public init(time: Double, pitch: Int, velocity: Int = 64, releaseTime: Double? = nil) {
        self.time = time; self.pitch = pitch; self.velocity = velocity; self.releaseTime = releaseTime
    }

    /// Hardware note-ons only; demo/test echoes never become learning data.
    public static func from(events: [MIDIEventRecord], includeTestOrigin: Bool = false, latencyOffset: Double = 0) -> [PerformedNote] {
        var out: [PerformedNote] = []
        var openIdx: [Int: Int] = [:]
        for e in events.sorted(by: { $0.monotonicNs < $1.monotonicNs }) {
            guard e.origin == .hardware || (includeTestOrigin && e.origin == .test) else { continue }
            let t = e.seconds - latencyOffset
            if e.type == .noteOn, let p = e.pitch {
                openIdx[Int(p)] = out.count
                out.append(PerformedNote(time: t, pitch: Int(p), velocity: Int(e.velocity ?? 64)))
            } else if e.type == .noteOff, let p = e.pitch, let i = openIdx[Int(p)] {
                out[i].releaseTime = t; openIdx[Int(p)] = nil
            }
        }
        return out
    }
}

// MARK: - Alignment

public struct AlignmentPair: Hashable {
    public let expectedIndex: Int?   // index into flattened expected notes
    public let performedIndex: Int?
}

public struct ExpectedNote: Hashable {
    public let group: Int
    public let noteID: String
    public let pitch: Int
    public let time: Double  // expected seconds (Tempo) or score position (Expressive)
    public let hand: Hand?
}

public struct AlignmentConfig {
    /// Weight of timing error in the match cost. 0 = order/pitch only (expressive/Wait logs).
    public var timeWeight: Double
    /// Maximum |Δt| (seconds) allowed for a match when timeWeight > 0.
    public var maxDeviation: Double
    /// Performed onsets closer than this are treated as one chord (order inside is ignored).
    public var chordWindow: Double
    public init(timeWeight: Double = 1, maxDeviation: Double = 0.6, chordWindow: Double = 0.08) {
        self.timeWeight = timeWeight; self.maxDeviation = maxDeviation; self.chordWindow = chordWindow
    }
    public static let tempo = AlignmentConfig()
    public static let orderOnly = AlignmentConfig(timeWeight: 0, maxDeviation: .infinity, chordWindow: 0.12)
}

/// Bounded dynamic-programming aligner (edit distance with pitch + time costs).
/// Missing one note never cascades into every later note being wrong (spec §5.1).
public enum Aligner {
    /// Performed notes in time order; notes struck within `chordWindow` of each other are re-ordered
    /// by the score time of their nearest same-pitch expected note (then pitch), so a rolled chord or a
    /// slightly late note followed quickly by the next one is not counted as an order error.
    public static func canonicalOrder(_ perf: [PerformedNote], chordWindow: Double, expected: [ExpectedNote] = [], useTime: Bool = false) -> [Int] {
        var byPitch: [Int: [Double]] = [:]
        for e in expected { byPitch[e.pitch, default: []].append(e.time) }
        func key(_ i: Int) -> (Double, Int) {
            let p = perf[i]
            if useTime, let ts = byPitch[p.pitch], let best = ts.min(by: { abs($0 - p.time) < abs($1 - p.time) }) { return (best, p.pitch) }
            return (0, p.pitch)
        }
        let idx = perf.indices.sorted { perf[$0].time < perf[$1].time }
        var out: [Int] = []; var cluster: [Int] = []
        func flush() { out += cluster.sorted { key($0) < key($1) }; cluster = [] }
        for i in idx {
            if let f = cluster.first, perf[i].time - perf[f].time > chordWindow { flush() }
            cluster.append(i)
        }
        flush()
        return out
    }

    public static func align(expected: [ExpectedNote], performed: [PerformedNote], config: AlignmentConfig) -> [AlignmentPair] {
        let eOrder = expected.indices.sorted { (expected[$0].time, expected[$0].pitch) < (expected[$1].time, expected[$1].pitch) }
        let pOrder = canonicalOrder(performed, chordWindow: config.chordWindow, expected: expected, useTime: config.timeWeight > 0)
        let n = eOrder.count, m = pOrder.count
        if n == 0 { return pOrder.map { AlignmentPair(expectedIndex: nil, performedIndex: $0) } }
        if m == 0 { return eOrder.map { AlignmentPair(expectedIndex: $0, performedIndex: nil) } }
        let gap = 1.0
        let inf = Double.greatestFiniteMagnitude / 4
        var cost = [[Double]](repeating: [Double](repeating: inf, count: m + 1), count: n + 1)
        var back = [[UInt8]](repeating: [UInt8](repeating: 0, count: m + 1), count: n + 1) // 1 diag,2 up(del),3 left(ins)
        cost[0][0] = 0
        for i in 1...n { cost[i][0] = Double(i) * gap; back[i][0] = 2 }
        for j in 1...m { cost[0][j] = Double(j) * gap; back[0][j] = 3 }
        for i in 1...n {
            let e = expected[eOrder[i - 1]]
            for j in 1...m {
                let p = performed[pOrder[j - 1]]
                var best = cost[i - 1][j] + gap, b: UInt8 = 2
                if cost[i][j - 1] + gap < best { best = cost[i][j - 1] + gap; b = 3 }
                if e.pitch == p.pitch {
                    let dt = abs(p.time - e.time)
                    if config.timeWeight == 0 || dt <= config.maxDeviation {
                        let mc = config.timeWeight == 0 ? 0 : config.timeWeight * min(dt / max(config.maxDeviation, 1e-6), 1) * 0.9
                        if cost[i - 1][j - 1] + mc < best { best = cost[i - 1][j - 1] + mc; b = 1 }
                    }
                }
                cost[i][j] = best; back[i][j] = b
            }
        }
        var pairs: [AlignmentPair] = []
        var i = n, j = m
        while i > 0 || j > 0 {
            switch back[i][j] {
            case 1: pairs.append(AlignmentPair(expectedIndex: eOrder[i - 1], performedIndex: pOrder[j - 1])); i -= 1; j -= 1
            case 2: pairs.append(AlignmentPair(expectedIndex: eOrder[i - 1], performedIndex: nil)); i -= 1
            default: pairs.append(AlignmentPair(expectedIndex: nil, performedIndex: pOrder[j - 1])); j -= 1
            }
        }
        return pairs.reversed()
    }
}

// MARK: - Metrics (spec §5.2)

public struct PitchMetrics: Codable, Hashable {
    public let tp: Int, fn: Int, fp: Int
    public var recall: Double? { tp + fn == 0 ? nil : Double(tp) / Double(tp + fn) }
    public var precision: Double? { tp + fp == 0 ? nil : Double(tp) / Double(tp + fp) }
    public var f1: Double? { 2 * tp + fp + fn == 0 ? nil : 2 * Double(tp) / Double(2 * tp + fp + fn) }
}

public struct TimingMetrics: Codable, Hashable {
    public let matchedGroups: Int
    public let medianAbsOnsetErrorMs: Double?
    public let inToleranceRatio: Double?
    public let normalizedIOIError: Double?
    /// group index with the largest systematic delay (for feedback), if any
    public let worstGroup: Int?
}

public struct HandSyncMetrics: Codable, Hashable {
    public let groups: Int
    public let medianAsyncMs: Double?
}

public struct AttemptAnalysis: Codable, Hashable {
    public let pitch: PitchMetrics
    public let timing: TimingMetrics?
    public let handSync: HandSyncMetrics?
    public let meanVelocity: Double?
    public let velocitySD: Double?
    public let missedGroups: [Int]
    public let extraNoteCount: Int
    public let alignmentConfidence: Double
    public let confidenceLow: Bool
    public let judgmentWithheld: Bool
    public let notes: [String]
}

public enum MetricsEngine {
    public static func median(_ xs: [Double]) -> Double? {
        guard !xs.isEmpty else { return nil }
        let s = xs.sorted(); let k = s.count / 2
        return s.count % 2 == 1 ? s[k] : (s[k - 1] + s[k]) / 2
    }

    public static func flatten(_ ex: Exercise, qpm: Double, anchor: Double) -> [ExpectedNote] {
        let secPerQuarter = 60.0 / qpm
        var out: [ExpectedNote] = []
        for g in ex.groups {
            for (k, p) in g.pitches.enumerated() {
                out.append(ExpectedNote(group: g.index, noteID: g.noteIDs[k], pitch: p, time: anchor + g.onset.double * secPerQuarter, hand: g.hands[k]))
            }
        }
        return out
    }

    /// Tolerance proportional to the reference IOI, clamped to the 40–120 ms hypothesis range (grade D).
    public static func tolerance(refIOI: Double) -> Double { min(max(refIOI * 0.25, 0.040), 0.120) }

    public static func analyze(exercise ex: Exercise, performed: [PerformedNote], qpm: Double, anchor: Double,
                               mode: AnalysisMode) -> AttemptAnalysis {
        let expressive = mode == .assessmentExpressive
        let expected = flatten(ex, qpm: qpm, anchor: anchor)
        let cfg: AlignmentConfig = expressive ? .orderOnly : AlignmentConfig(timeWeight: 1, maxDeviation: max(0.35, 60.0 / qpm * 0.75), chordWindow: 0.08)
        let pairs = Aligner.align(expected: expected, performed: performed, config: cfg)
        let tp = pairs.filter { $0.expectedIndex != nil && $0.performedIndex != nil }.count
        let fn = pairs.filter { $0.performedIndex == nil }.count
        let fp = pairs.filter { $0.expectedIndex == nil }.count
        let pitch = PitchMetrics(tp: tp, fn: fn, fp: fp)

        // group-level onset estimate = median performed time of matched notes
        var groupTimes: [Int: [Double]] = [:]
        var groupHandTimes: [Int: [Hand: [Double]]] = [:]
        for pr in pairs { if let e = pr.expectedIndex, let p = pr.performedIndex {
            let en = expected[e]; groupTimes[en.group, default: []].append(performed[p].time)
            if let h = en.hand { groupHandTimes[en.group, default: [:]][h, default: []].append(performed[p].time) }
        } }
        let groupExpected = Dictionary(grouping: expected, by: \.group).mapValues { $0[0].time }
        let gIdx = groupExpected.keys.sorted()
        let missed = gIdx.filter { groupTimes[$0] == nil }

        var timing: TimingMetrics? = nil
        let matchedG = gIdx.filter { groupTimes[$0] != nil }
        if !expressive && matchedG.count >= 3 {
            var errs: [Double] = []; var within = 0; var worst: (Int, Double)? = nil
            for (k, g) in gIdx.enumerated() {
                guard let ts = groupTimes[g], let t = median(ts) else { continue }
                let err = t - groupExpected[g]!
                errs.append(abs(err))
                let next = k + 1 < gIdx.count ? groupExpected[gIdx[k + 1]]! : groupExpected[g]! + 60 / qpm
                let prev = k > 0 ? groupExpected[gIdx[k - 1]]! : groupExpected[g]! - 60 / qpm
                let ioi = min(next - groupExpected[g]!, groupExpected[g]! - prev)
                if abs(err) <= tolerance(refIOI: ioi) { within += 1 }
                if err > 0, err > (worst?.1 ?? 0) { worst = (g, err) }
            }
            var ioiErr: [Double] = []
            for k in 1..<matchedG.count {
                let a = matchedG[k - 1], b = matchedG[k]
                let ref = groupExpected[b]! - groupExpected[a]!
                guard ref > 0, let ta = median(groupTimes[a]!), let tb = median(groupTimes[b]!) else { continue }
                ioiErr.append(abs((tb - ta) - ref) / ref)
            }
            timing = TimingMetrics(matchedGroups: matchedG.count, medianAbsOnsetErrorMs: median(errs).map { $0 * 1000 },
                                   inToleranceRatio: Double(within) / Double(matchedG.count),
                                   normalizedIOIError: ioiErr.isEmpty ? nil : ioiErr.reduce(0, +) / Double(ioiErr.count),
                                   worstGroup: (worst?.1 ?? 0) > 0.08 ? worst?.0 : nil)
        }
        var asyncs: [Double] = []
        for (_, hs) in groupHandTimes { if let l = hs[.L].flatMap(median), let r = hs[.R].flatMap(median) { asyncs.append(abs(l - r) * 1000) } }
        let sync = asyncs.isEmpty ? nil : HandSyncMetrics(groups: asyncs.count, medianAsyncMs: median(asyncs))
        let vel = performed.map { Double($0.velocity) }
        let mean = vel.isEmpty ? nil : vel.reduce(0, +) / Double(vel.count)
        let sd = mean.map { m in sqrt(vel.map { ($0 - m) * ($0 - m) }.reduce(0, +) / Double(max(vel.count, 1))) }
        let expectedCount = max(expected.count, 1)
        let conf = Double(tp) / Double(expectedCount)
        let low = performed.count < max(2, expected.count / 3) || conf < 0.3
        var notes: [String] = []
        if low { notes.append("정렬 신뢰도가 낮아 점수와 숙련도를 갱신하지 않습니다.") }
        return AttemptAnalysis(pitch: pitch, timing: timing, handSync: sync, meanVelocity: mean, velocitySD: sd,
                               missedGroups: missed, extraNoteCount: fp, alignmentConfidence: conf, confidenceLow: low,
                               judgmentWithheld: expressive && timing == nil, notes: notes)
    }
}

public enum AnalysisMode: String, Codable { case tempo, assessmentFixed, assessmentExpressive }

// MARK: - Wait mode (spec §5.1): no time limit, no rhythm score

public struct WaitModeTracker {
    public let exercise: Exercise
    public private(set) var current = 0
    public private(set) var remaining: Set<Int> = []
    public private(set) var extraNotes: [(group: Int, pitch: Int)] = []
    public private(set) var completedGroups = 0
    public private(set) var struckPitches: [Int: [Int]] = [:]

    public init(exercise: Exercise) {
        self.exercise = exercise
        remaining = Set(exercise.groups.first?.pitches ?? [])
    }

    public var isFinished: Bool { current >= exercise.groups.count }
    public var missingPitches: [Int] { remaining.sorted() }

    public enum Outcome: Equatable { case accepted, advanced, extra, finished, ignored }

    /// Only fresh note-ons count. A key already held from the previous group (or the pedal)
    /// cannot satisfy the next group.
    @discardableResult
    public mutating func noteOn(_ pitch: Int) -> Outcome {
        guard !isFinished else { return .ignored }
        if remaining.contains(pitch) {
            remaining.remove(pitch)
            struckPitches[current, default: []].append(pitch)
            if remaining.isEmpty {
                completedGroups += 1; current += 1
                if isFinished { return .finished }
                remaining = Set(exercise.groups[current].pitches)
                return .advanced
            }
            return .accepted
        }
        extraNotes.append((current, pitch))
        return .extra
    }

    public mutating func skipGroup() {
        guard !isFinished else { return }
        current += 1
        remaining = isFinished ? [] : Set(exercise.groups[current].pitches)
    }

    /// Pitch metrics for a Wait attempt: every expected note eventually played (TP), extras are FP.
    public var pitchMetrics: PitchMetrics {
        let expected = exercise.groups.prefix(current).reduce(0) { $0 + $1.pitches.count }
        let tp = struckPitches.values.reduce(0) { $0 + $1.count }
        return PitchMetrics(tp: tp, fn: max(0, expected - tp), fp: extraNotes.count)
    }
}
