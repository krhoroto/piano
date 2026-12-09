import Foundation

/// Articulation / role bits of a note (same values as tools/library/build_library.py ART_BITS).
public enum NoteFlag {
    public static let grace = 1
    public static let tieContinuation = 2
    public static let staccato = 4
    public static let accent = 8
    public static let tenuto = 16
    public static let fermata = 32
    public static let staccatissimo = 64
    public static let marcato = 128
    public static let trill = 256
    public static let prall = 1024
    public static let mordent = 2048
    public static let turn = 4096
    public static let portato = 8192
}

/// One written note in performance order (repeats unfolded). Times are in quarter notes.
public struct PlayableNote: Hashable {
    public var id: String          // what the score highlights (app note ID or SVG element ID)
    public var q: Double           // onset, quarters from the start of the performance
    public var graceQ: Double      // grace notes: offset before q (negative quarters); 0 otherwise
    public var dur: Double         // written duration in quarters (tie continuations are separate notes)
    public var pitch: Int
    public var hand: Hand?
    public var voice: Int
    public var bar: Int
    public var flags: Int
    public var scoreQ: Double      // printed position (quarters) — for score following
    /// learned from real performances (tools/perfcal): velocity against the local loudness (voicing),
    /// and onset offset in ms (chord spread, melody lead). 0 when the piece has no shaping data.
    public var shapeVel: Double = 0
    public var shapeOnMs: Double = 0

    public init(id: String, q: Double, graceQ: Double = 0, dur: Double, pitch: Int, hand: Hand?, voice: Int = 0,
                bar: Int = 0, flags: Int = 0, scoreQ: Double? = nil) {
        self.id = id; self.q = q; self.graceQ = graceQ; self.dur = dur; self.pitch = pitch; self.hand = hand
        self.voice = voice; self.bar = bar; self.flags = flags; self.scoreQ = scoreQ ?? q
    }
    public func has(_ f: Int) -> Bool { flags & f != 0 }
}

public struct TimedMark: Hashable { public var q: Double; public var text: String
    public init(q: Double, text: String) { self.q = q; self.text = text } }
public struct SpanMark: Hashable { public var q: Double; public var q2: Double?; public var text: String
    public init(q: Double, q2: Double?, text: String) { self.q = q; self.q2 = q2; self.text = text } }
public struct PedalChange: Hashable { public var q: Double; public var down: Bool
    public init(q: Double, down: Bool) { self.q = q; self.down = down } }
public struct ShapePoint: Hashable { public var q: Double; public var tempo: Double; public var level: Double }
public struct TempoPoint: Hashable { public var q: Double; public var qpm: Double
    public init(q: Double, qpm: Double) { self.q = q; self.qpm = qpm } }
public struct BarStart: Hashable { public var q: Double; public var bar: Int
    public init(q: Double, bar: Int) { self.q = q; self.bar = bar } }
public struct MeterChange: Hashable { public var q: Double; public var num: Int; public var den: Int
    public init(q: Double, num: Int, den: Int) { self.q = q; self.num = num; self.den = den } }

/// Broad style period: decides defaults the edition leaves open (pedal where none is printed,
/// how detached unslurred notes are, how much the top voice leads).
public enum MusicPeriod: String, Codable { case baroque, classical, romantic }

/// Everything the expressive renderer needs: notes plus the edition's markings.
public struct PlayableMusic {
    public var id: String
    public var notes: [PlayableNote]
    public var dynamics: [TimedMark] = []      // pp, p, mf, f, sf, fp …
    public var hairpins: [SpanMark] = []       // text "cresc" | "dim"
    public var texts: [TimedMark] = []         // cresc., dim., smorz., dolce …
    public var pedal: [PedalChange] = []
    public var slurs: [SpanMark] = []
    public var tempoMap: [TempoPoint] = []
    public var agogic: [TimedMark] = []        // rit | accel | atempo | fermata
    /// Written directions as playback effects (tools/library/directions.py): legato, legatissimo, staccato,
    /// leggiero, soft, dolce, forza, marcato, canto, espressivo, rubato, steady over [q, q2); tenuto/accent at q;
    /// cresc/dim ramps. Empty for older data: the renderer then reads cresc./dim. from `texts`.
    public var touch: [SpanMark] = []
    /// true when tempoMap is per-bar timing measured from real pianists' recordings (rubato, held
    /// cadenzas and fermatas included), so the renderer adds no rule-based tempo shaping on top
    public var tempoFromPerformances = false
    /// Phrase shaping predicted from ~1,000 real performances (tools/perfcal): per onset group, log tempo
    /// deviation to the next onset and loudness deviation from the section's level. Empty = rules only.
    public var shape: [ShapePoint] = []
    public var bars: [BarStart] = []
    public var meters: [MeterChange] = []
    public var trills: [SpanMark] = []
    public var arpeggios: [TimedMark] = []     // text = hand "0" (R) / "1" (L)
    public var startDynamic = "mf"
    public var period: MusicPeriod = .romantic
    /// The edition prints no pedalling but the music needs it (Moonlight I: "senza sordini").
    public var pedalWithBass = false
    /// classical-era library pieces without printed pedalling: short presses after each bass change (pianists
    /// pedal Pathétique II ~54% of the time, not never; Mozart was taken for romantic and pedalled 90%)
    public var lightPedal = false

    public init(id: String, notes: [PlayableNote]) { self.id = id; self.notes = notes }

    public var endQ: Double { notes.map { $0.q + $0.dur }.max() ?? 0 }
}

// MARK: - Listening library (tools/library → Resources/Library/<id>/piece.json)

public struct LibraryVerification: Codable, Hashable {
    public let status: String                 // checked | singleSource
    public let notesConfirmed: Double?
    public let refCoverage: Double?
    public let against: [String]
    public let corrections: Int

    /// Korean one-liner for the piece info sheet.
    public var summaryKo: String {
        guard status == "checked", let c = notesConfirmed else {
            return "독립된 두 번째 악보 자료가 없어 대조 검증을 하지 못했어요 (출처 판본 그대로)."
        }
        let pct = String(format: "%.1f", c * 100)
        var s = "음 \(pct)%가 \(against.joined(separator: ", "))와 일치해요."
        if corrections > 0 { s += " 자료들이 함께 가리킨 오류 \(corrections)곳을 고쳤어요." }
        return s
    }
}

public struct LibrarySource: Codable, Hashable {
    public let edition: String
    public let license: String
    public let encoder: String
    public let mutopiaId: String
}

/// One row of Library/manifest.json.
public struct LibraryEntry: Codable, Hashable, Identifiable {
    public let id: String
    public let title: String
    public let titleEn: String
    public let composer: String
    public let collection: String
    public let order: Int
    public let verification: LibraryVerification
    public let durationHintSec: Double?
    public let character: String
    public let source: LibrarySource
}

public struct LibraryManifest: Codable { public let pieces: [LibraryEntry] }

public enum LibraryDecodeError: Error { case badFormat(String) }

public extension PlayableMusic {
    /// Decodes a library piece.json (arrays of arrays, see tools/library/build_library.py).
    static func library(_ data: Data) throws -> PlayableMusic {
        guard let o = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw LibraryDecodeError.badFormat("root") }
        func rows(_ k: String) -> [[Any]] { (o[k] as? [Any])?.compactMap { $0 as? [Any] } ?? [] }
        func d(_ x: Any?) -> Double? { (x as? NSNumber)?.doubleValue }
        func i(_ x: Any?) -> Int { (x as? NSNumber)?.intValue ?? 0 }
        func s(_ x: Any?) -> String { x as? String ?? "" }
        let id = s(o["id"])
        var notes: [PlayableNote] = []
        let shapeN = rows("shapeN")
        for (k, r) in rows("perf").enumerated() where r.count >= 9 {
            // [k, t, g, dur, pitch, hand, voice, bar, flags]
            var n = PlayableNote(id: "n\(i(r[0]))", q: d(r[1]) ?? 0, graceQ: d(r[2]) ?? 0, dur: d(r[3]) ?? 0,
                                 pitch: i(r[4]), hand: i(r[5]) == 0 ? .R : .L, voice: i(r[6]), bar: i(r[7]), flags: i(r[8]))
            if k < shapeN.count, shapeN[k].count >= 2 { n.shapeVel = d(shapeN[k][0]) ?? 0; n.shapeOnMs = d(shapeN[k][1]) ?? 0 }
            notes.append(n)
        }
        var m = PlayableMusic(id: id, notes: notes)
        m.dynamics = rows("dyn").compactMap { r in d(r.first).map { TimedMark(q: $0, text: s(r.count > 1 ? r[1] : nil)) } }
        m.hairpins = rows("hairpin").compactMap { r in d(r.first).map { SpanMark(q: $0, q2: d(r.count > 1 ? r[1] : nil), text: s(r.count > 2 ? r[2] : nil)) } }
        m.texts = rows("text").compactMap { r in d(r.first).map { TimedMark(q: $0, text: s(r.count > 1 ? r[1] : nil)) } }
        m.pedal = rows("pedal").compactMap { r in d(r.first).map { PedalChange(q: $0, down: i(r.count > 1 ? r[1] : nil) == 1) } }
        m.slurs = rows("slur").compactMap { r in d(r.first).map { SpanMark(q: $0, q2: d(r.count > 1 ? r[1] : nil), text: i(r.count > 3 ? r[3] : nil) == 1 ? "phrase" : "slur") } }
        m.tempoMap = rows("tempoMap").compactMap { r in
            guard let q = d(r.first), r.count > 1, let v = d(r[1]), v > 0 else { return nil }
            return TempoPoint(q: q, qpm: v)
        }
        m.agogic = rows("agogic").compactMap { r in d(r.first).map { TimedMark(q: $0, text: s(r.count > 1 ? r[1] : nil)) } }
        m.touch = rows("touch").compactMap { r in d(r.first).map { SpanMark(q: $0, q2: $0 + (d(r.count > 2 ? r[2] : nil) ?? 0), text: s(r.count > 1 ? r[1] : nil)) } }
        m.bars = rows("bars").compactMap { r in d(r.first).map { BarStart(q: $0, bar: i(r.count > 1 ? r[1] : nil)) } }
        m.meters = rows("time").compactMap { r in d(r.first).map { MeterChange(q: $0, num: max(1, i(r.count > 1 ? r[1] : nil)), den: max(1, i(r.count > 2 ? r[2] : nil))) } }
        m.trills = rows("trill").compactMap { r in d(r.first).map { SpanMark(q: $0, q2: d(r.count > 1 ? r[1] : nil), text: "tr") } }
        m.arpeggios = rows("arpeggio").compactMap { r in d(r.first).map { TimedMark(q: $0, text: "\(i(r.count > 1 ? r[1] : nil))") } }
        m.shape = rows("shapeG").compactMap { r in
            guard r.count >= 3, let q = d(r[0]) else { return nil }
            return ShapePoint(q: q, tempo: d(r[1]) ?? 0, level: d(r[2]) ?? 0)
        }
        m.startDynamic = (o["startDyn"] as? String) ?? "mf"
        m.tempoFromPerformances = s(o["tempoSource"]).hasPrefix("performances")
        let composer = s(o["composer"])
        m.period = composer.contains("바흐") ? .baroque
            : (composer.contains("베토벤") || composer.contains("모차르트") || composer.contains("하이든")) ? .classical : .romantic
        m.lightPedal = m.period == .classical
        if m.tempoMap.isEmpty { m.tempoMap = [TempoPoint(q: 0, qpm: d(o["defaultQPM"]) ?? 80)] }
        return m
    }

    /// The Moonlight movements: app score asset (notes with app IDs, performance segments) plus the
    /// markings LilyPond engraved (Notation/<id>/marks.json, score time), unfolded the same way.
    static func movement(_ asset: ScoreAsset, marks: Data?, qpm: Double) -> PlayableMusic {
        let segs: [(Double, Double)] = asset.performanceSegments.compactMap { $0.count == 2 ? ($0[0].double, $0[1].double) : nil }
        let all = asset.notes.sorted { $0.onset < $1.onset }
        var o: [String: Any] = [:]
        if let marks, let x = try? JSONSerialization.jsonObject(with: marks) as? [String: Any] { o = x }
        func rows(_ k: String) -> [[Any]] { (o[k] as? [Any])?.compactMap { $0 as? [Any] } ?? [] }
        func d(_ x: Any?) -> Double? { (x as? NSNumber)?.doubleValue }
        func s(_ x: Any?) -> String { x as? String ?? "" }

        var notes: [PlayableNote] = []
        var bars: [BarStart] = []
        var map: [(a: Double, b: Double, t0: Double)] = []
        var t0 = 0.0
        let shapeN = o["shapeN"] as? [String: Any] ?? [:]     // note id → one [vdev, adev] per time it is played
        var occurrence: [String: Int] = [:]
        for (a, b) in segs {
            map.append((a, b, t0))
            for n in all where n.onset.double >= a - 1e-9 && n.onset.double < b - 1e-9 {
                let k = occurrence[n.id, default: 0]; occurrence[n.id] = k + 1
                var f = 0
                if n.grace { f |= NoteFlag.grace }
                if n.tieContinuation { f |= NoteFlag.tieContinuation }
                for art in n.articulations {
                    switch art {
                    case "staccato": f |= NoteFlag.staccato
                    case "accent": f |= NoteFlag.accent
                    case "tenuto": f |= NoteFlag.tenuto
                    case "fermata": f |= NoteFlag.fermata
                    case "trill": f |= NoteFlag.trill
                    case "staccatissimo": f |= NoteFlag.staccatissimo
                    case "marcato": f |= NoteFlag.marcato
                    default: break
                    }
                }
                var pn = PlayableNote(id: n.id, q: t0 + n.onset.double - a, graceQ: n.grace ? -0.25 : 0, dur: n.duration.double,
                                      pitch: n.pitch, hand: n.hand, voice: n.staff == "up" ? (n.voice.contains("main") || n.voice.hasSuffix("VA") ? 0 : 1) : 2,
                                      bar: n.measure, flags: f, scoreQ: n.onset.double)
                if let lst = shapeN[n.id] as? [[Any]], k < lst.count, lst[k].count >= 2 {
                    pn.shapeVel = d(lst[k][0]) ?? 0; pn.shapeOnMs = d(lst[k][1]) ?? 0
                }
                notes.append(pn)
            }
            // bar starts inside the segment: bar 0 is the pickup, bar k starts at pickup + (k-1)·L
            let L = asset.measureLength.double, pick = asset.pickup?.double ?? 0
            if pick > 0 && a < pick { bars.append(BarStart(q: t0, bar: 0)) }
            var k = 1
            while pick + Double(k - 1) * L < b - 1e-9 {
                let st = pick + Double(k - 1) * L
                if st >= a - 1e-9 { bars.append(BarStart(q: t0 + st - a, bar: k)) }
                k += 1
            }
            t0 += b - a
        }
        /// score time → every performance time it is played at
        func perfTimes(_ x: Double) -> [Double] { map.filter { x >= $0.a - 1e-9 && x < $0.b - 1e-9 }.map { $0.t0 + x - $0.a } }
        func perfSpan(_ x: Double, _ x2: Double?) -> [(Double, Double?)] {
            var out: [(Double, Double?)] = []
            for seg in map where x >= seg.a - 1e-9 && x < seg.b - 1e-9 {
                var end: Double? = nil
                if let y = x2 { end = seg.t0 + min(y, seg.b) - seg.a }
                out.append((seg.t0 + x - seg.a, end))
            }
            return out
        }
        var m = PlayableMusic(id: asset.id, notes: notes.sorted { ($0.q, $0.pitch) < ($1.q, $1.pitch) })
        m.bars = bars.sorted { $0.q < $1.q }
        for r in rows("dyn") { if let x = d(r.first) { for t in perfTimes(x) { m.dynamics.append(TimedMark(q: t, text: s(r.count > 1 ? r[1] : nil))) } } }
        for r in rows("text") { if let x = d(r.first) { for t in perfTimes(x) { m.texts.append(TimedMark(q: t, text: s(r.count > 1 ? r[1] : nil))) } } }
        for r in rows("agogic") { if let x = d(r.first) { for t in perfTimes(x) { m.agogic.append(TimedMark(q: t, text: s(r.count > 1 ? r[1] : nil))) } } }
        for r in rows("pedal") { if let x = d(r.first) { for t in perfTimes(x) { m.pedal.append(PedalChange(q: t, down: (r.count > 1 ? (r[1] as? NSNumber)?.intValue : 0) == 1)) } } }
        for r in rows("hairpin") { if let x = d(r.first) { for (t, t2) in perfSpan(x, d(r.count > 1 ? r[1] : nil)) { m.hairpins.append(SpanMark(q: t, q2: t2, text: s(r.count > 2 ? r[2] : nil))) } } }
        for r in rows("slur") { if let x = d(r.first) { for (t, t2) in perfSpan(x, d(r.count > 1 ? r[1] : nil)) { m.slurs.append(SpanMark(q: t, q2: t2, text: "slur")) } } }
        for r in rows("trill") { if let x = d(r.first) { for (t, t2) in perfSpan(x, d(r.count > 1 ? r[1] : nil)) { m.trills.append(SpanMark(q: t, q2: t2, text: "tr")) } } }
        var tm: [TempoPoint] = []
        let factors = rows("tempoFactors")
        if factors.isEmpty { tm = [TempoPoint(q: 0, qpm: qpm)] }
        for r in factors { if let x = d(r.first), r.count > 1, let f = d(r[1]) { for t in perfTimes(x) { tm.append(TempoPoint(q: t, qpm: qpm * f)) } } }
        // a repeat jumps back over a tempo change: restate the tempo in force at each segment start
        for seg in map {
            let inForce = factors.compactMap { r -> (Double, Double)? in
                guard let x = d(r.first), r.count > 1, let f = d(r[1]) else { return nil }; return (x, f)
            }.filter { $0.0 <= seg.a + 1e-9 }.last?.1 ?? 1
            tm.append(TempoPoint(q: seg.t0, qpm: qpm * inForce))
        }
        m.tempoMap = Dictionary(tm.map { ($0.q, $0) }, uniquingKeysWith: { a, _ in a }).values.sorted { $0.q < $1.q }
        if m.tempoMap.isEmpty { m.tempoMap = [TempoPoint(q: 0, qpm: qpm)] }
        m.meters = [MeterChange(q: 0, num: Int(asset.timeSignature.split(separator: "/").first ?? "4") ?? 4,
                                den: Int(asset.timeSignature.split(separator: "/").last ?? "4") ?? 4)]
        m.startDynamic = (o["startDyn"] as? String) ?? "p"
        m.shape = rows("shapeG").compactMap { r in
            guard r.count >= 3, let q = d(r[0]) else { return nil }
            return ShapePoint(q: q, tempo: d(r[1]) ?? 0, level: d(r[2]) ?? 0)
        }
        m.period = .classical
        m.pedalWithBass = asset.movement == "I"
        if m.dynamics.isEmpty {     // older assets without marks.json: dynamics attached to notes
            for n in m.notes { if let a = asset.notes.first(where: { $0.id == n.id }) { for dd in a.dynamics { m.dynamics.append(TimedMark(q: n.q, text: dd)) } } }
        }
        if m.pedal.isEmpty, let pm = asset.pedal {
            for p in pm { for t in perfTimes(p.onset.double) { m.pedal.append(PedalChange(q: t, down: p.type == "down")) } }
        }
        m.dynamics.sort { $0.q < $1.q }; m.texts.sort { $0.q < $1.q }; m.agogic.sort { $0.q < $1.q }
        m.pedal.sort { ($0.q, $0.down ? 1 : 0) < ($1.q, $1.down ? 1 : 0) }
        m.hairpins.sort { $0.q < $1.q }; m.slurs.sort { $0.q < $1.q }
        return m
    }
}
