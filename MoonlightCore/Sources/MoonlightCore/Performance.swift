import Foundation

/// A pedal mark from the edition (asset `pedal`).
public struct PedalMark: Codable, Hashable {
    public let onset: Rational
    public let type: String    // "down" | "up"
}

/// One sounding note of a rendered performance.
public struct RenderedNote: Hashable {
    public let noteID: String
    public let pitch: Int
    public let hand: Hand?
    public let onSec: Double
    public let offSec: Double
    public let velocity: Int
    /// Printed score position (quarters from the start of the movement) — used to follow the score.
    public let scoreQ: Double
}

public struct BarTime: Hashable {
    public let sec: Double
    public let bar: Int
}

public struct PerformedPedal: Hashable {
    public let atSec: Double
    public let down: Bool
}

/// A score rendered into time: notes with dynamics-based velocity, voicing, articulation,
/// tie chains, grace notes and pedal. Used for 듣기 (phrase) and 감상 (whole movement),
/// through the app synth or the connected piano (MIDI out).
public struct Performance: Hashable {
    public let notes: [RenderedNote]        // sorted by onSec
    public let pedals: [PerformedPedal]
    public let qpm: Double
    public let duration: Double
    public let pedalSource: String           // "edition" | "auto (bass changes)" | "none"
    /// When each bar starts (for the transport's bar display and bar-accurate seeking).
    public var barTimes: [BarTime] = []

    /// Bar number sounding at time t.
    public func bar(at t: Double) -> Int? {
        var lo = 0, hi = barTimes.count - 1, ans: Int? = nil
        while lo <= hi {
            let mid = (lo + hi) / 2
            if barTimes[mid].sec <= t + 0.0005 { ans = barTimes[mid].bar; lo = mid + 1 } else { hi = mid - 1 }
        }
        return ans
    }

    /// Note IDs sounding / just struck at time t (for the score cursor), newest onset group.
    public func cursor(at t: Double) -> [String] {
        guard let i = lastOnsetIndex(atOrBefore: t) else { return [] }
        let on = notes[i].onSec
        return notes.filter { abs($0.onSec - on) < 0.0005 }.map(\.noteID)
    }

    /// Score position (quarters) of the most recent onset at time t.
    public func scorePosition(at t: Double) -> Double? {
        guard let i = lastOnsetIndex(atOrBefore: t) else { return nil }
        let n = notes[i]
        return n.scoreQ + max(0, t - n.onSec) * qpm / 60
    }

    func lastOnsetIndex(atOrBefore t: Double) -> Int? {
        var lo = 0, hi = notes.count - 1, ans: Int? = nil
        while lo <= hi {
            let mid = (lo + hi) / 2
            if notes[mid].onSec <= t + 0.0005 { ans = mid; lo = mid + 1 } else { hi = mid - 1 }
        }
        return ans
    }

    /// Key events for a note list: one key per pitch (see below). Priority 0 = key up, 2 = key down.
    static func keyEvents(_ notes: [RenderedNote], channel: UInt8) -> [(Double, Int, [UInt8])] {
        var out: [(Double, Int, [UInt8])] = []
        // One key per pitch: a piano (and the iPad sampler) cannot hold the same key twice, and a
        // note-off for pitch P silences every sounding P. So when two notes of the same pitch overlap
        // (legato repeated notes, a unison between voices or hands), the earlier note's late note-off
        // used to cut the new note off a few ms after it started — heard as "dropped" chord notes.
        // Per pitch: a note that starts while the key is still down re-strikes it (off, then on, at the
        // same instant) and the key is released at the later of the two ends; notes that start
        // together (< 15 ms) are one strike at the louder velocity.
        let byPitch = Dictionary(grouping: notes.indices, by: { notes[$0].pitch })
        for (pitch, idx) in byPitch {
            let sorted = idx.sorted { (notes[$0].onSec, notes[$0].offSec) < (notes[$1].onSec, notes[$1].offSec) }
            var openOn = -1.0, openEnd = -1.0, openVel = 0, openOut = -1
            func flush() { if openOut >= 0 { out.append((openEnd, 0, [0x80 | channel, UInt8(pitch), 0])) } }
            for i in sorted {
                let n = notes[i]
                let vel = max(1, min(127, n.velocity))
                if openOut >= 0 && n.onSec - openOn < 0.015 {
                    // same strike: louder velocity wins, key held to the later end
                    if vel > openVel { out[openOut].2[2] = UInt8(vel); openVel = vel }
                    openEnd = max(openEnd, n.offSec)
                    continue
                }
                if openOut >= 0 && openEnd > n.onSec {
                    out.append((n.onSec, 0, [0x80 | channel, UInt8(pitch), 0]))      // release, then re-strike
                    openEnd = max(openEnd, n.offSec)
                } else {
                    flush()
                    openEnd = n.offSec
                }
                out.append((n.onSec, 2, [0x90 | channel, UInt8(pitch), UInt8(vel)]))
                openOn = n.onSec; openVel = vel; openOut = out.count - 1
            }
            flush()
        }
        return out
    }

    /// MIDI 1.0 bytes in time order (channel 1). Note-offs before note-ons at equal times.
    /// For a real piano: the piano does its own pedal and has plenty of voices.
    public func midiMessages(channel: UInt8 = 0) -> [(sec: Double, bytes: [UInt8])] {
        var out = Self.keyEvents(notes, channel: channel)
        for p in pedals { out.append((p.atSec, p.down ? 1 : 0, [0xB0 | channel, 64, p.down ? 127 : 0])) }
        return out.sorted { ($0.0, $0.1) < ($1.0, $1.1) }.map { ($0.0, $0.2) }
    }

    /// Messages for the iPad sampler. The sampler stacks a new voice for every strike under the sustain
    /// pedal and steals voices when it runs out, which drops notes in dense pedalled passages (reported
    /// in La Campanella). So the pedal is played into the note lengths instead of sent as CC64: a note
    /// released under the pedal rings until the pedal lifts, at most `ring` seconds (a real string has
    /// decayed by then). Re-striking a ringing key releases it first, and at most `maxVoices` keys sound
    /// at once: the longest-sounding one makes room for a new strike.
    public func samplerMessages(channel: UInt8 = 0, maxVoices: Int = 40, ring: Double = 2.0) -> [(sec: Double, bytes: [UInt8])] {
        // pedal-down spans
        var spans: [(Double, Double)] = []
        var downAt: Double?
        for p in pedals.sorted(by: { $0.atSec < $1.atSec }) {
            if p.down { if downAt == nil { downAt = p.atSec } }
            else if let d = downAt { spans.append((d, p.atSec)); downAt = nil }
        }
        if let d = downAt { spans.append((d, .infinity)) }
        func liftAfter(_ t: Double) -> Double? {
            var lo = 0, hi = spans.count - 1
            while lo <= hi {
                let mid = (lo + hi) / 2
                if spans[mid].1 <= t { lo = mid + 1 } else if spans[mid].0 > t { hi = mid - 1 } else { return spans[mid].1 }
            }
            return nil
        }
        let held = notes.map { n -> RenderedNote in
            guard let up = liftAfter(n.offSec) else { return n }
            return RenderedNote(noteID: n.noteID, pitch: n.pitch, hand: n.hand, onSec: n.onSec,
                                offSec: max(n.offSec, min(up, n.offSec + ring)), velocity: n.velocity, scoreQ: n.scoreQ)
        }
        let events = Self.keyEvents(held, channel: channel).sorted { ($0.0, $0.1) < ($1.0, $1.1) }
        var out: [(sec: Double, bytes: [UInt8])] = []
        var sounding: [UInt8: Double] = [:]          // pitch -> strike time
        for e in events {
            let pitch = e.2[1]
            if e.1 == 2 {
                if sounding.count >= maxVoices, let oldest = sounding.filter({ $0.key != pitch }).min(by: { $0.value < $1.value }) {
                    out.append((e.0, [0x80 | channel, oldest.key, 0]))
                    sounding[oldest.key] = nil
                }
                sounding[pitch] = e.0
                out.append((e.0, e.2))
            } else if sounding[pitch] != nil {        // a key already released to make room stays released
                sounding[pitch] = nil
                out.append((e.0, e.2))
            }
        }
        return out
    }
}

public enum PerformanceBuilder {
    static let dynamicVelocity: [String: Int] = ["ppp": 30, "pp": 40, "p": 52, "mp": 62, "mf": 74, "f": 88, "ff": 102, "fff": 112]
    static let accents: Set<String> = ["sf", "sfz", "fz", "rfz", "fp", "sfp"]

    /// 듣기 for one phrase (or any note list), hands filtered.
    public static func phrase(_ notes: [ScoreNote], hand: HandSelection, qpm: Double, autoPedal: Bool = false) -> Performance {
        let sel = notes.filter { n in
            switch hand { case .both: return true; case .right: return n.hand == .R; case .left: return n.hand == .L }
        }
        let start = notes.map(\.onset).min() ?? .zero
        return render(sel, all: notes, segments: [(start, (notes.map { $0.onset + $0.duration }.max() ?? start))],
                      qpm: qpm, pedalMarks: [], autoPedal: autoPedal)
    }

    /// 감상: the whole movement in performance order (repeats unfolded), edition pedalling,
    /// or pedal changes with the bass where the edition prints none (1st movement: "senza sordini").
    /// `hand` lets the app play one hand while you play the other (반주).
    public static func movement(_ asset: ScoreAsset, qpm: Double, hand: HandSelection = .both) -> Performance {
        let segs = asset.performanceSegments.compactMap { s -> (Rational, Rational)? in s.count == 2 ? (s[0], s[1]) : nil }
        let marks = asset.pedal ?? []
        let sel = asset.notes.filter { n in
            switch hand { case .both: return true; case .right: return n.hand != .L; case .left: return n.hand == .L }
        }
        return render(sel, all: asset.notes, segments: segs, qpm: qpm, pedalMarks: marks, autoPedal: marks.isEmpty && asset.movement == "I")
    }

    static func render(_ sel: [ScoreNote], all: [ScoreNote], segments: [(Rational, Rational)], qpm: Double,
                       pedalMarks: [PedalMark], autoPedal: Bool) -> Performance {
        let spq = 60.0 / qpm
        // running dynamic level per staff, in printed order
        var level: [String: Int] = [:]
        var velocityOf: [String: Int] = [:]
        for n in all.sorted(by: { $0.onset < $1.onset }) {
            var accent = 0
            for d in n.dynamics {
                if let v = dynamicVelocity[d] { level[n.staff] = v; level["*"] = v }
                if accents.contains(d) { accent = 20; if d == "fp" || d == "sfp" { level[n.staff] = dynamicVelocity["p"] } }
            }
            var v = (level[n.staff] ?? level["*"] ?? 56) + accent
            if n.articulations.contains("accent") { v += 12 }
            velocityOf[n.id] = v
        }
        // voicing: the top note of the right hand sings a little above the rest; a separate melody voice more
        let topOfRH: Set<String> = {
            var best: [Rational: ScoreNote] = [:]
            for n in sel where n.hand == .R && !n.grace { if let b = best[n.onset], b.pitch >= n.pitch { continue }; best[n.onset] = n }
            return Set(best.values.map(\.id))
        }()
        var bassOf: [Rational: Int] = [:]
        for n in sel where n.hand == .L && !n.grace { bassOf[n.onset] = min(bassOf[n.onset] ?? 999, n.pitch) }
        let voices = Set(sel.filter { $0.hand == .R }.map(\.voice))
        let melodyVoice: String? = voices.count > 1 ? voices.sorted().first : nil
        // tie chains: duration of a struck note includes its continuations
        let contByKey = Dictionary(grouping: all.filter(\.tieContinuation), by: { "\($0.pitch)@\($0.onset)" })
        func tiedDuration(_ n: ScoreNote) -> Rational {
            var d = n.duration, end = n.onset + n.duration
            while let c = contByKey["\(n.pitch)@\(end)"]?.first { d = d + c.duration; end = end + c.duration }
            return d
        }

        var notes: [RenderedNote] = []
        var pedals: [PerformedPedal] = []
        var t0 = 0.0
        let fermataOnsets = Set(sel.filter { $0.articulations.contains("fermata") }.map(\.onset))
        for (a, b) in segments {
            let segNotes = sel.filter { $0.onset >= a && $0.onset < b && !$0.tieContinuation }
            // fermata: hold the bar a little longer — every later onset in the segment shifts
            let fermatas = fermataOnsets.filter { $0 >= a && $0 < b }.sorted()
            func shift(_ q: Rational) -> Double { Double(fermatas.filter { $0 < q }.count) * 0.8 * spq * 2 }
            for n in segNotes {
                let base = t0 + (n.onset - a).double * spq + shift(n.onset)
                var dur = tiedDuration(n).double * spq
                if n.articulations.contains("staccato") { dur *= 0.45 } else { dur *= 0.94 }
                if n.articulations.contains("fermata") { dur += 0.8 * spq * 2 }
                var v = velocityOf[n.id] ?? 56
                // balance (ADR-007): the left hand shares the dynamic level; its bass note is supported,
                // so it is never lost under the melody (it used to be 4 below the level)
                if n.hand == .R {
                    if let m = melodyVoice, n.voice == m { v += 10 } else if topOfRH.contains(n.id) { v += 6 }
                } else if bassOf[n.onset] == n.pitch { v += 4 }
                let on = n.grace ? max(0, base - 0.07) : base
                let off = n.grace ? on + 0.06 : on + max(0.04, dur)
                notes.append(RenderedNote(noteID: n.id, pitch: n.pitch, hand: n.hand, onSec: on, offSec: off,
                                           velocity: v, scoreQ: n.onset.double))
            }
            // pedal
            if !pedalMarks.isEmpty {
                for p in pedalMarks where p.onset >= a && p.onset < b {
                    let at = t0 + (p.onset - a).double * spq + shift(p.onset)
                    pedals.append(PerformedPedal(atSec: p.type == "down" ? at + 0.03 : max(0, at - 0.01), down: p.type == "down"))
                }
            } else if autoPedal {
                let bassOnsets = Set(sel.filter { $0.staff == "down" && $0.onset >= a && $0.onset < b && !$0.tieContinuation && !$0.grace }.map(\.onset)).sorted()
                for q in bassOnsets {
                    let at = t0 + (q - a).double * spq + shift(q)
                    pedals.append(PerformedPedal(atSec: max(0, at - 0.02), down: false))
                    pedals.append(PerformedPedal(atSec: at + 0.05, down: true))
                }
            }
            t0 += (b - a).double * spq + shift(b)
        }
        if pedals.last?.down == true { pedals.append(PerformedPedal(atSec: t0 + 0.3, down: false)) }
        notes.sort { ($0.onSec, $0.pitch) < ($1.onSec, $1.pitch) }
        return Performance(notes: notes, pedals: pedals.sorted { $0.atSec < $1.atSec }, qpm: qpm,
                           duration: max(t0, notes.map(\.offSec).max() ?? 0),
                           pedalSource: !pedalMarks.isEmpty ? "edition" : autoPedal ? "auto (bass changes)" : "none")
    }

    /// Typical performance tempo (quarters per minute) for 감상; the user can change it.
    public static func concertQPM(_ movement: String) -> Double {
        switch movement { case "I": return 56; case "II": return 168; default: return 168 }
    }
}
