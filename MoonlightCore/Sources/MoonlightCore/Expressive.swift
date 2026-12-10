import Foundation

/// How a performance is shaped. "악보대로" follows the edition with a steady pulse (tempo moves only at printed directions);
/// the named presets are *approximations* built from traits that critics and the pianists themselves
/// have publicly described (tempo choices, dynamic range, rubato, pedalling, voicing). They are rules,
/// not copies of recordings, and the app says so wherever they appear.
public struct InterpretationStyle: Hashable, Identifiable {
    public let id: String
    public let name: String            // Korean display name
    public let traits: String          // what the preset models, Korean
    public let suits: [String]         // composers this preset is best known for (Korean names)

    public var tempo = 1.0             // × the edition / typical tempo
    public var rubato = 0.05           // phrase-arc tempo flexibility (0…0.12)
    public var ritDepth = 0.38         // how much rit./rall. slows (fraction): 0.38 → 1.6× the beat, the pianists' median
    public var finalRit = 0.25         // slowing over the last bars
    /// × distance from mf. Placed inside the spread real pianists show (ASAP, 44 performances: p→f
    /// 10th/25th/50th/75th/90th percentile = 4/7.5/12/16/19 velocity steps): 1.0 ≈ the median pianist,
    /// 0.55 ≈ the narrow quarter, 1.25–1.35 ≈ the widest tenth. Which pianist sits where is an
    /// approximation from published descriptions; these famous pianists are not in the data.
    public var dynRange = 1.0
    public var dynOffset = 0.0         // velocity shift
    public var phraseDyn = 5.0         // velocity swell to the middle of a phrase
    public var melody = 10.0           // top voice above the rest
    public var bass = 4.0              // lowest left-hand note
    public var inner = 6.0             // inner voices below the level
    public var metric = 3.0            // downbeat weight
    public var accent = 14.0           // > sf marcato
    public var legato = 0.03           // overlap (s) inside slurs
    public var detached = 0.94         // duration ratio outside slurs
    public var pedal = 1.0             // 0 = never, 1 = edition marks (+ harmony pedal for romantic music without marks)
    public var pedalLift = 0.0         // lift this much earlier (s) — cleaner pedalling
    public var melodyLead = 0.018      // melody sounds this much before the beat (s)
    public var velJitter = 3.0
    public var timeJitter = 0.006
    public var arpeggioStep = 0.035    // s between notes of a rolled chord
    public var trillRate = 13.0        // notes per second
    /// × the shaping learned from real performances (tempo arcs, phrase loudness): 1 = the pianists' consensus
    public var shaping = 1.0
    /// × the phrase timing learned from real performances (tools/perfcal shapeG tempo, smoothed over a beat).
    /// 0 for "악보대로" (the user wants a steady beat there). The named styles use it so their rubato follows the
    /// music the way pianists' does, instead of a generic arc: measured (ASAP, 28 pieces) every pianist moves the
    /// half-bar pulse by ~5–25 % (log s.d.); the old arcs gave 1–3 %, below the steadiest pianist.
    public var learnedTempo = 0.0

    public init(id: String, name: String, traits: String, suits: [String]) {
        self.id = id; self.name = name; self.traits = traits; self.suits = suits
    }

    public static let disclaimer = "피아니스트 스타일은 평론과 인터뷰로 널리 알려진 연주 특징(빠르기, 셈여림 폭, 루바토, 페달, 성부 균형)을 규칙으로 흉내 낸 근사치예요. 실제 녹음을 복제하거나 본인이 연주한 것이 아니에요."

    public static let score: InterpretationStyle = {
        var s = InterpretationStyle(id: "score", name: "악보대로", traits: "판본의 빠르기·셈여림·페달을 그대로 따라요. 빠르기는 악보에 적힌 지시(rit., a tempo, 빠르기말, 늘임표)에서만 바뀌고, 그 밖에서는 고르고 정확한 박으로 연주해요.", suits: [])
        // a steady, accurate pulse: the tempo moves only where the edition prints it (rit., a tempo, tempo words,
        // fermatas). The user: "사람같이 하자는 건 일부러 흔드는 게 아니라 … 정확하고 매끄럽게".
        s.rubato = 0; s.finalRit = 0; s.phraseDyn = 4; s.timeJitter = 0.002; s.melodyLead = 0.01
        return s
    }()

    public static let kissin: InterpretationStyle = {
        var s = InterpretationStyle(id: "kissin", name: "키신 스타일 (근사)", traits: "넓은 셈여림 폭, 깊고 단단한 저음, 오케스트라처럼 큰 소리와 또렷한 선율, 극적인 리타르단도.", suits: ["쇼팽", "리스트", "라흐마니노프", "베토벤"])
        s.dynRange = 1.25; s.bass = 8; s.melody = 12; s.rubato = 0.06; s.ritDepth = 0.45; s.finalRit = 0.32
        s.accent = 18; s.metric = 4; s.phraseDyn = 7; s.shaping = 1.15
        s.learnedTempo = 2.5
        return s
    }()

    public static let cho: InterpretationStyle = {
        var s = InterpretationStyle(id: "cho", name: "조성진 스타일 (근사)", traits: "투명한 음색과 절제된 페달, 우아하고 유연한 루바토, 섬세한 여린 소리, 노래하는 선율.", suits: ["쇼팽", "드뷔시", "모차르트", "베토벤"])
        s.tempo = 1.02; s.rubato = 0.075; s.dynRange = 1.05; s.dynOffset = -3; s.melody = 12; s.inner = 8
        s.pedalLift = 0.05; s.legato = 0.025; s.phraseDyn = 6; s.melodyLead = 0.022; s.shaping = 1.25
        s.learnedTempo = 2.6
        return s
    }()

    public static let tsujii: InterpretationStyle = {
        var s = InterpretationStyle(id: "tsujii", name: "츠지이 노부유키 스타일 (근사)", traits: "따뜻하고 고른 레가토, 풍부한 페달, 서두르지 않는 안정된 빠르기, 자연스럽게 부풀었다 가라앉는 프레이즈.", suits: ["쇼팽", "리스트", "베토벤", "라흐마니노프"])
        s.tempo = 0.97; s.rubato = 0.05; s.legato = 0.05; s.detached = 0.98; s.phraseDyn = 8; s.melody = 10
        s.pedalLift = -0.02; s.velJitter = 2; s.timeJitter = 0.004
        s.learnedTempo = 2.0
        return s
    }()

    public static let rubinstein: InterpretationStyle = {
        var s = InterpretationStyle(id: "rubinstein", name: "루빈스타인 스타일 (근사)", traits: "감상에 빠지지 않는 고귀한 쇼팽: 안정된 빠르기, 절제된 루바토, 따뜻하고 꽉 찬 음색.", suits: ["쇼팽"])
        s.tempo = 1.03; s.rubato = 0.035; s.ritDepth = 0.3; s.finalRit = 0.18; s.dynRange = 0.9; s.dynOffset = 3; s.melody = 11; s.bass = 6
        s.shaping = 0.85
        s.learnedTempo = 1.8
        return s
    }()

    public static let gould: InterpretationStyle = {
        var s = InterpretationStyle(id: "gould", name: "굴드 스타일 (근사)", traits: "페달 없이 또렷하게 끊는 터치, 흔들림 없는 박, 모든 성부를 대등하게 들려주는 바흐.", suits: ["바흐"])
        s.tempo = 1.06; s.rubato = 0.008; s.ritDepth = 0.2; s.finalRit = 0.08; s.dynRange = 0.55; s.phraseDyn = 1.5
        s.melody = 3; s.bass = 3; s.inner = 1; s.legato = 0; s.detached = 0.55; s.pedal = 0; s.metric = 2
        s.melodyLead = 0; s.timeJitter = 0.003; s.shaping = 0.3
        s.learnedTempo = 0.8
        return s
    }()

    public static let horowitz: InterpretationStyle = {
        var s = InterpretationStyle(id: "horowitz", name: "호로비츠 스타일 (근사)", traits: "벼락같은 저음과 날카로운 악센트, 갑작스러운 여린 소리, 대담한 루바토와 빠른 손놀림.", suits: ["리스트", "라흐마니노프", "쇼팽"])
        s.tempo = 1.05; s.rubato = 0.085; s.dynRange = 1.35; s.bass = 10; s.accent = 22; s.melody = 12
        s.ritDepth = 0.45; s.arpeggioStep = 0.024; s.trillRate = 15; s.shaping = 1.35
        s.learnedTempo = 3.0
        return s
    }()

    public static let all: [InterpretationStyle] = [.score, .kissin, .cho, .tsujii, .rubinstein, .gould, .horowitz]
    public static func named(_ id: String) -> InterpretationStyle { all.first { $0.id == id } ?? .score }
}

/// Deterministic random numbers, so the same piece and style always sound the same.
struct SplitMix64 {
    var state: UInt64
    init(seed: String) {
        var h: UInt64 = 0xcbf29ce484222325
        for b in seed.utf8 { h = (h ^ UInt64(b)) &* 0x100000001b3 }
        state = h
    }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    /// roughly normal, mean 0, sd 1 (sum of uniforms)
    mutating func gauss() -> Double {
        var s = 0.0
        for _ in 0..<4 { s += Double(next() % 10_000) / 10_000 }
        return (s - 2) * 1.73
    }
}

/// Turns notes + markings into a human-shaped performance (ADR-007):
///  * tempo: the edition's tempo map × phrase arcs (push to the middle, relax into the cadence),
///    rit./accel./a tempo, fermatas, a final ritardando
///  * dynamics: one level shared by both hands (so the left hand is never left behind), hairpins and
///    cresc./dim. as ramps, a swell inside each phrase, accents
///  * balance: melody on top, bass supported, inner voices softer, metric weight
///  * touch: legato overlap inside slurs, staccato/tenuto, melody lead, rolled chords, ornaments,
///    small human timing and velocity variance
///  * pedal: the edition's marks (syncopated: lift on the beat, press just after), or a harmony pedal
///    with the bass where romantic music prints none
public enum ExpressiveRenderer {
    /// longest a fermata stretches a note to (seconds), unless the note is written longer
    public static let fermataMaxHold = 5.0
    /// MIDI velocity per printed dynamic, measured from real performances: ASAP's aligned Disklavier
    /// recordings (Yamaha e-Competition; 44 performances of Chopin Ballades 1 & 4, Etude op. 10/12,
    /// Beethoven op. 13 & 27/2), median note velocity under each printed level, per pianist, then the
    /// median across pianists: pp 50, p 63, f 75, ff 78.5, fff 84 (mp/mf too rare to measure: interpolated).
    /// Pianists keep p→f far narrower than the printed signs suggest (median 12 velocity steps;
    /// 10th–90th percentile 4–19). Rendering adds ≈4 on average (melody, accents, phrasing), so the
    /// table sits that much under the measured medians. tools/dyncal reproduces the numbers.
    static let levels: [String: Double] = ["ppp": 37, "pp": 45, "p": 56, "mp": 62, "mf": 66, "f": 71, "ff": 75, "fff": 81]
    static let center = 66.0
    /// a hairpin with no printed goal moves about one level step
    static let rampStep = 7.0
    static let accentMarks: Set<String> = ["sf", "sfz", "fz", "rfz", "sffz", "fp", "sfp"]

    public static func render(_ music: PlayableMusic, style: InterpretationStyle, hand: HandSelection = .both,
                              speed: Double = 1.0) -> Performance {
        let all = music.notes.sorted { ($0.q, $0.graceQ, $0.pitch) < ($1.q, $1.graceQ, $1.pitch) }
        guard !all.isEmpty else {
            return Performance(notes: [], pedals: [], qpm: 60, duration: 0, pedalSource: "none")
        }
        var rng = SplitMix64(seed: music.id + style.id)
        let endQ = all.map { $0.q + $0.dur }.max() ?? 0
        let baroque = music.period == .baroque

        // ---- structure: bars, beats, phrases
        let bars = music.bars.isEmpty ? [BarStart(q: 0, bar: 1)] : music.bars
        let barQs = bars.map(\.q)
        func barLength(at q: Double) -> Double {
            let i = lastIndex(barQs, q)
            if let i, i + 1 < barQs.count { return barQs[i + 1] - barQs[i] }
            let m = meter(music.meters, q); return Double(m.num) * 4 / Double(m.den)
        }
        // phrases: groups of 4 bars (2 when bars are long), refined to end where slurs end
        var phraseStarts: [Double] = []
        do {
            var i = 0
            if barQs.count > 1, barQs[0] < 0.01, barQs[1] - barQs[0] < barLength(at: barQs[1]) * 0.75 { phraseStarts.append(0); i = 1 }
            while i < barQs.count {
                phraseStarts.append(barQs[i])
                let long = barLength(at: barQs[i]) >= 6
                i += long ? 2 : 4
            }
            if phraseStarts.first.map({ $0 > 0.01 }) ?? true { phraseStarts.insert(0, at: 0) }
        }
        func phrasePos(_ q: Double) -> Double {
            guard let i = lastIndex(phraseStarts, q) else { return 0 }
            let a = phraseStarts[i], b = i + 1 < phraseStarts.count ? phraseStarts[i + 1] : endQ
            return b > a ? min(1, max(0, (q - a) / (b - a))) : 0
        }

        // ---- written directions over a passage (legatissimo, sotto voce, leggiero …): which apply at q
        let touch = music.touch
        func touchAt(_ q: Double) -> Set<String> {
            var k = Set<String>()
            for t in touch {
                let end = t.q2 ?? t.q
                if end > t.q + 1e-6 { if q >= t.q - 1e-6 && q < end - 1e-6 { k.insert(t.text) } }
                else if abs(q - t.q) < 0.05 { k.insert(t.text) }
            }
            return k
        }
        func rubatoScale(_ q: Double) -> Double {
            let k = touchAt(q)
            return k.contains("rubato") ? 1.8 : k.contains("steady") ? 0.3 : 1
        }

        // ---- tempo factor per position
        let measured = music.tempoFromPerformances
        let rubato = style.rubato * (baroque ? 0.4 : 1) * (measured ? 0.25 : 1)
        let agogic = measured ? [] : music.agogic.sorted { $0.q < $1.q }
        func agogicFactor(_ q: Double) -> Double {
            guard let i = lastIndex(agogic.map(\.q), q) else { return 1 }
            let e = agogic[i]
            // measured (ASAP, 64 rit./accel./fermata marks in 30 pieces): pianists reach their rit. within about a
            // bar, slowing to ~1.6× the beat (Ballade 4, Brahms 118/2: 1.3–2.8×), and an accel. to ~1.45× the speed
            // (Ballade 4 bars 74, 162, 198). The old 22 % over two bars / +12 % was half and a quarter of that.
            let span = max(2.0, barLength(at: e.q))
            let x = min(1, (q - e.q) / span)
            switch e.text {
            case "rit":
                // never stuck slow without an "a tempo": after the rit. has run its course the pulse eases back
                // over a bar or so instead of jumping (a jump back sounded like a stall then a rush)
                let slow = 1 - style.ritDepth * smooth(x)
                let back = (q - e.q - span * 1.5) / span
                return back <= 0 ? slow : slow + (1 - slow) * smooth(min(1, back))
            case "accel":
                if q - e.q > span * 2.5 { return 1 }
                return 1 + 0.4 * smooth(x)
            default: return 1
            }
        }
        let finalSpan = max(2.0, barLength(at: endQ - 0.01) * 1.5)
        // ---- shaping learned from real performances (tools/perfcal): replaces the rule-based phrase arcs,
        // phrase swells, voicing and melody lead when the piece has it. Printed directions still come first.
        let shaped = !music.shape.isEmpty
        let shapeQ = music.shape.map(\.q)
        func shapeAt(_ q: Double) -> ShapePoint? { lastIndex(shapeQ, q + 1e-6).map { music.shape[$0] } }
        // learned phrase timing for the named styles: smoothed over ±1 beat so it shapes phrases, never single notes
        let lt = (measured || !shaped) ? 0 : style.learnedTempo
        var shapeSmooth: [Double] = []
        if lt > 0 {
            let sh = music.shape
            var lo = 0, hi2 = 0, sum = 0.0
            for k in 0..<sh.count {
                while hi2 < sh.count, sh[hi2].q <= sh[k].q + 1 { sum += sh[hi2].tempo; hi2 += 1 }
                while lo < hi2, sh[lo].q < sh[k].q - 1 { sum -= sh[lo].tempo; lo += 1 }
                shapeSmooth.append(sum / Double(max(1, hi2 - lo)))
            }
        }
        func learnedFactor(_ q: Double) -> Double {
            guard lt > 0, let i = lastIndex(shapeQ, q + 1e-6) else { return 1 }
            var v = shapeSmooth[i]
            if i + 1 < shapeQ.count, shapeQ[i + 1] > shapeQ[i] {
                let x = (q - shapeQ[i]) / (shapeQ[i + 1] - shapeQ[i]); v += (shapeSmooth[i + 1] - v) * min(1, max(0, x))
            }
            let d = lt * v
            return exp(0.3 * tanh(d / 0.3))       // soft limit ±30 %
        }
        func tempoFactor(_ q: Double) -> Double {
            // The learned per-phrase tempo curve (tools/perfcal) is no longer applied: with its gain it moved the
            // pulse by up to ±27 % from beat to beat, which the user heard as artificial wobble. Timing now follows
            // the printed directions; only the named pianist styles add their (smooth, phrase-long) rubato.
            let x = phrasePos(q)
            let r = rubato * (touch.isEmpty ? 1 : rubatoScale(q))
            var f = 1 + r * (0.6 * sin(.pi * x) - 0.25) - r * 1.2 * pow(max(0, (x - 0.8) / 0.2), 2)
            f *= agogicFactor(q) * learnedFactor(q)
            let toEnd = endQ - q
            if toEnd < finalSpan && !measured { f *= 1 - style.finalRit * smooth(1 - toEnd / finalSpan) }
            return max(0.3, f)
        }
        let tmap = music.tempoMap.isEmpty ? [TempoPoint(q: 0, qpm: 80)] : music.tempoMap.sorted { $0.q < $1.q }
        let tq = tmap.map(\.q)
        func baseQPM(_ q: Double) -> Double { tmap[lastIndex(tq, q) ?? 0].qpm }

        // fermatas: extra time after the held note
        var holds: [(q: Double, sec: Double)] = []
        for n in all where n.has(NoteFlag.fermata) && !n.has(NoteFlag.grace) && !measured {
            // the pause comes where the next note would start: a chord held under a fermata while a cadenza runs in
            // another voice (Ballade 4 bar 134) is held first, then the run is played (pianists: 4–6 s on the chord)
            let nextOn = all.first(where: { $0.q > n.q + 1e-6 && !$0.has(NoteFlag.grace) })?.q ?? (n.q + n.dur)
            let endAt = min(n.q + n.dur, nextOn)
            // User rule (2026-12-10): a fermata holds the note about twice its written length — but a long note
            // in a slow tempo is already long: pianists hold the whole note at most ~5 s (ASAP, 26 fermatas in
            // 9 pieces: 1–2.7 s notes got +1–2.6 s; Tempest's 4–7 s Largo chords got nothing extra). So the hold is
            // max(written, min(2 × written, 5 s)), measured at the tempo actually played there (rit. included).
            let localQPM = max(10, baseQPM(n.q) * style.tempo * speed * tempoFactor(n.q + n.dur / 2))
            let written = n.dur * 60 / localQPM
            let extraSec = max(0, min(written, Self.fermataMaxHold - written))
            if let k = holds.firstIndex(where: { abs($0.q - endAt) < 0.01 }) { holds[k].sec = max(holds[k].sec, extraSec) }
            else { holds.append((endAt, extraSec)) }
        }
        holds.sort { $0.q < $1.q }

        // time grid
        let h = 0.0625
        let steps = Int((endQ + 4) / h) + 2
        var T = [Double](repeating: 0, count: steps + 1)
        var hi = 0
        // free runs: a cadenza or ornamental run printed in small notes as one odd tuplet (Ballade 4 bar 134:
        // 33 notes in a beat; Nocturne 9/2's 11- and 22-note turns) is not played at that arithmetic speed:
        // pianists take ~10–12 notes a second (Ballade 4: 23 s for that bar against 5 s at the written speed)
        var runCount = [[Int]](repeating: [0, 0], count: steps + 1)
        if !measured {
            var seen = Set<String>()
            for n in all where !n.has(NoteFlag.grace) && n.dur > 0 && n.dur < 0.2 {
                let x = n.dur * 48
                guard abs(x - x.rounded()) > 0.02 else { continue }        // 1/8, 1/12, 1/16 … of a beat are ordinary
                let key = "\(n.hand == .L ? 1 : 0)|\(Int((n.q * 960).rounded()))"
                guard seen.insert(key).inserted else { continue }
                let i = min(steps, max(0, Int(n.q / h)))
                runCount[i][n.hand == .L ? 1 : 0] += 1
            }
        }
        for i in 0..<steps {
            let q = Double(i) * h
            let qpm = baseQPM(q) * style.tempo * speed * tempoFactor(q + h / 2)
            var dt = h * 60 / max(10, qpm)
            if let c = runCount[i].max(), c > 0 { dt = max(dt, Double(c) / (MelodyCal.runRate * speed)) }
            // the hold belongs to the step that ENDS at the fermata's release, so the note after it waits.
            // (It used to land in the step that starts there: the next note came in on time and the pause
            // fell right after it — Tempest bar 2: the Allegro's first note, then a 3 s stall.)
            while hi < holds.count, holds[hi].q <= q + h + 1e-9 {
                if holds[hi].q > q + 1e-9 { dt += holds[hi].sec }
                hi += 1
            }
            T[i + 1] = T[i] + dt
        }
        func time(_ q: Double) -> Double {
            let x = max(0, q) / h
            let i = min(steps - 1, Int(x))
            return T[i] + (T[i + 1] - T[i]) * (x - Double(i))
        }
        func secPerQ(_ q: Double) -> Double { (time(q + 0.25) - time(q)) * 4 }

        // ---- dynamics: breakpoints shared by both hands
        func scaled(_ v: Double) -> Double { center + (v - center) * style.dynRange + style.dynOffset }
        var points: [(q: Double, v: Double)] = [(0, scaled(levels[music.startDynamic] ?? center))]
        var accentsAt: [Double: Double] = [:]
        let dyn = music.dynamics.sorted { $0.q < $1.q }
        let levelMarks = dyn.filter { levels[$0.text] != nil || $0.text == "fp" || $0.text == "sfp" }
        func levelBefore(_ q: Double) -> Double {
            var v = points[0].v
            for p in points where p.q <= q + 1e-9 { v = p.v }
            return v
        }
        // ramps (hairpins, cresc./dim. words) end at the next printed level if it goes their way
        var ramps: [(q: Double, q2: Double, cresc: Bool)] = []
        for hp in music.hairpins {
            let c = hp.text.lowercased().hasPrefix("cresc")
            ramps.append((hp.q, hp.q2 ?? hp.q + 4, c))
        }
        for t in touch where t.text == "cresc" || t.text == "dim" {
            ramps.append((t.q, t.q2 ?? t.q + barLength(at: t.q) * 2, t.text == "cresc"))
        }
        for t in music.texts where touch.isEmpty {
            let s = t.text.lowercased()
            if s.hasPrefix("cresc") || s.contains("crescendo") || s.hasPrefix("molto cresc") || s.hasPrefix("poco cresc") || s.contains("rinforz") {
                ramps.append((t.q, t.q + barLength(at: t.q) * 2, true))
            } else if s.hasPrefix("dim") || s.hasPrefix("decresc") || s.hasPrefix("descresc") || s.hasPrefix("smorz") || s.hasPrefix("calando") || s.hasPrefix("morendo") || s.hasPrefix("perdendo") {
                ramps.append((t.q, t.q + barLength(at: t.q) * 2, false))
            }
        }
        for m in levelMarks {
            let v = scaled(levels[m.text == "fp" || m.text == "sfp" ? "p" : m.text] ?? center)
            points.append((m.q, v))
            if m.text == "fp" || m.text == "sfp" { accentsAt[m.q] = style.accent * 1.2 }
        }
        for m in dyn where accentMarks.contains(m.text) && m.text != "fp" && m.text != "sfp" { accentsAt[m.q] = style.accent * 1.3 }
        points.sort { $0.q < $1.q }
        // insert ramps: from the level at the start to the next printed level in that direction, else ± one step
        var rampPoints: [(q: Double, v: Double)] = []
        for r in ramps.sorted(by: { $0.q < $1.q }) {
            let v0 = levelBefore(r.q)
            let nextMark = levelMarks.first { $0.q > r.q + 0.01 && $0.q <= r.q2 + barLength(at: r.q2) * 2 }
            var target = r.cresc ? v0 + rampStep * style.dynRange : v0 - rampStep * style.dynRange
            var end = r.q2
            if let n = nextMark, let lv = levels[n.text] {
                let v = scaled(lv)
                if (r.cresc && v > v0) || (!r.cresc && v < v0) { target = v; end = min(max(r.q2, r.q + 0.5), n.q - 0.01) }
            }
            rampPoints.append((r.q, v0)); rampPoints.append((max(end, r.q + 0.25), target))
        }
        // merged envelope: step at printed levels, linear inside ramps, held otherwise
        var env = points.map { (q: $0.q, v: $0.v, step: true) } + rampPoints.map { (q: $0.q, v: $0.v, step: false) }
        env.sort { ($0.q, $0.step ? 0 : 1) < ($1.q, $1.step ? 0 : 1) }
        let envQ = env.map(\.q)
        func level(_ q: Double) -> Double {
            guard let i = lastIndex(envQ, q) else { return env.first?.v ?? center }
            let a = env[i]
            if i + 1 < env.count, !env[i + 1].step, env[i + 1].q > a.q {
                let b = env[i + 1]
                return a.v + (b.v - a.v) * (q - a.q) / (b.q - a.q)
            }
            return a.v
        }

        // ---- voices: melody (top of the right hand), bass (bottom of the left hand)
        var topRH: [Double: Int] = [:], bottomLH: [Double: Int] = [:], rhCount: [Double: Int] = [:]
        for n in all where !n.has(NoteFlag.grace) && !n.has(NoteFlag.tieContinuation) {
            if n.hand != .L { topRH[n.q] = max(topRH[n.q] ?? -1, n.pitch); rhCount[n.q, default: 0] += 1 }
            else { bottomLH[n.q] = min(bottomLH[n.q] ?? 999, n.pitch) }
        }
        // a held melody note keeps its role while the accompaniment moves below it (Moonlight I triplets):
        // the top struck note is melody only if nothing higher in the right hand is still sounding
        do {
            var held: [(end: Double, pitch: Int)] = []
            var lastQ = -1.0
            for n in all where n.hand != .L && !n.has(NoteFlag.grace) && !n.has(NoteFlag.tieContinuation) {
                if n.q > lastQ + 1e-6 {
                    held.removeAll { $0.end <= n.q + 1e-6 }
                    if let top = topRH[n.q], let hmax = held.map(\.pitch).max(), hmax > top { topRH[n.q] = -1 }
                    lastQ = n.q
                }
                held.append((n.q + n.dur, n.pitch))
            }
        }
        let melodyBoost = style.melody * (baroque ? 0.35 : 1)
        let bassBoost = style.bass * (baroque ? 0.6 : 1)

        // ---- slurs: is this note inside one (and not its last note)?
        let slurs = music.slurs.compactMap { s -> (Double, Double)? in s.q2.map { (s.q, $0) } }
        func inSlur(_ q: Double) -> Bool { slurs.contains { q >= $0.0 - 1e-6 && q < $0.1 - 1e-6 } }

        // ---- tie chains (performance order): struck note → full duration
        var tieExtra: [Int: Double] = [:]
        do {
            var open: [String: Int] = [:]          // "hand|pitch|endQ" → index of struck note
            for (i, n) in all.enumerated() where !n.has(NoteFlag.grace) {
                let key = { (q: Double) in "\(n.hand?.rawValue ?? "-")|\(n.pitch)|\(Int((q * 96).rounded()))" }
                if n.has(NoteFlag.tieContinuation), let j = open[key(n.q)] {
                    tieExtra[j, default: 0] += n.dur
                    open.removeValue(forKey: key(n.q))
                    open[key(n.q + n.dur)] = j
                } else if !n.has(NoteFlag.tieContinuation) {
                    open[key(n.q + n.dur)] = i
                }
            }
        }

        // ---- trills etc.: which pitch is the upper neighbour here? (diatonic guess from nearby notes)
        func upper(_ n: PlayableNote) -> Int {
            var c1 = 0, c2 = 0
            for m in all where abs(m.q - n.q) < 8 {
                let pc = ((m.pitch - n.pitch) % 12 + 12) % 12
                if pc == 1 { c1 += 1 } else if pc == 2 { c2 += 1 }
            }
            return n.pitch + (c1 > c2 ? 1 : 2)
        }
        func lower(_ n: PlayableNote) -> Int {
            var c1 = 0, c2 = 0
            for m in all where abs(m.q - n.q) < 8 {
                let pc = ((n.pitch - m.pitch) % 12 + 12) % 12
                if pc == 1 { c1 += 1 } else if pc == 2 { c2 += 1 }
            }
            return n.pitch - (c1 >= c2 ? 1 : 2)
        }
        let trillStarts = Set(music.trills.map { Int(($0.q * 96).rounded()) })

        // rolled chords
        var arpAt: [String: Bool] = [:]
        for a in music.arpeggios { arpAt["\(Int((a.q * 96).rounded()))|\(a.text)"] = true }

        // ---- render notes
        var out: [RenderedNote] = []
        func keep(_ n: PlayableNote) -> Bool {
            switch hand { case .both: return true; case .right: return n.hand != .L; case .left: return n.hand == .L }
        }
        // chord groups for rolling
        let groups = Dictionary(grouping: all.indices.filter { !all[$0].has(NoteFlag.grace) && !all[$0].has(NoteFlag.tieContinuation) },
                                by: { "\(Int((all[$0].q * 96).rounded()))|\(all[$0].hand == .L ? 1 : 0)" })
        var strikeOn: [Int: Double] = [:]
        for (i, n) in all.enumerated() where !n.has(NoteFlag.tieContinuation) {
            let qk = Int((n.q * 96).rounded())
            let beatSec = secPerQ(n.q)
            var on = time(n.q)
            // grace notes: just before the beat
            if n.has(NoteFlag.grace) {
                let g = n.graceQ < 0 ? n.graceQ : -0.25
                // a quick acciaccatura just before the beat: its spacing follows the beat only up to a moderate
                // tempo (in a Largo a sixteenth-note grace came ~0.3 s early and sounded like a written note)
                on = time(n.q) + max(-0.35, g * min(beatSec, 0.5) * 0.55)
                let v = level(n.q) - 6 + rng.gauss() * style.velJitter
                if keep(n) {
                    out.append(RenderedNote(noteID: n.id, pitch: n.pitch, hand: n.hand, onSec: max(0, on), offSec: max(0, on) + 0.09,
                                            velocity: clampVel(v), scoreQ: n.scoreQ))
                }
                continue
            }
            let isMelody = n.hand != .L && topRH[n.q] == n.pitch
            let isBass = n.hand == .L && bottomLH[n.q] == n.pitch
            let dir = touch.isEmpty ? [] : touchAt(n.q)
            // velocity
            var v = level(n.q)
            if dir.contains("soft") { v -= 4 }                    // sotto voce, mezza voce, con sordina
            if dir.contains("dolce") { v -= 2 }
            if dir.contains("leggiero") { v -= 3 }
            if dir.contains("forza") { v += 4 }                   // con forza, pesante, appassionato
            if dir.contains("marcato") { v += 3 }
            if dir.contains("tenuto") { v += 2 }
            if dir.contains("accent") { v += style.accent }
            if isMelody && dir.contains("canto") { v += 5 }       // il canto marcato: the tune above the rest
            if isMelody && dir.contains("espressivo") { v += 3 }
            let tune = max(0.25, min(1, (n.dur + (tieExtra[i] ?? 0) - 0.3) / 0.45))
            if shaped {
                // phrase loudness and voicing as pianists play this kind of passage (the model already
                // weighs written accents a little, so the rule accent below is lighter)
                // (baroque scores print almost no dynamics: the pianists' phrase shading is all there is, and
                // the model's prediction is shrunk toward the mean, so Bach came out ~1/3 of the pianists' range)
                v += (0.5 + 0.5 * style.phraseDyn / 4) * (shapeAt(n.q)?.level ?? 0) * (baroque ? MelodyCal.baroquePhrase : 1)
                // the left hand is never left behind (the user's standing ask): accompaniment at most a little
                // under the level, the bass at or above it, whatever the average pianist does
                var sv = n.shapeVel
                if n.hand == .L { sv = max(sv, isBass ? 2 : -3) } else { sv = min(sv, MelodyCal.rhCap) }
                v += style.melody / 10 * sv
                // the tune over the accompaniment: real pianists put the top line +8…19 above the other notes
                // of the chord (ASAP), the model's voicing alone gave +4…6
                // only over other right-hand notes struck with it: a single right-hand line keeps the hand
                // balance the user asked for (the left hand is never left behind)
                if isMelody && (rhCount[n.q] ?? 0) > 1 { v += style.melody / 10 * MelodyCal.lift * tune }
            } else {
                let x = phrasePos(n.q)
                v += style.phraseDyn * (sin(.pi * x) - 0.35) * (baroque ? 0.4 : 1)
                // a single running line (Moonlight triplets, Bach figuration) is texture, not a tune:
                // short notes get only a little of the melody lift, long ones all of it
                if isMelody { v += melodyBoost * tune } else if isBass { v += bassBoost } else { v -= style.inner * (n.hand == .L ? 0.35 : 1) }
                if let bi = lastIndex(barQs, n.q), abs(barQs[bi] - n.q) < 0.01 { v += style.metric }
            }
            // an accent is one notch of stress (≈ +8…10 velocity at the default style), not a jump of two dynamic
            // levels: the same weight with or without the learned shaping
            let acc = 0.65
            if n.has(NoteFlag.accent) { v += style.accent * acc }
            if n.has(NoteFlag.marcato) { v += style.accent * 1.3 * acc }
            if let a = accentsAt[n.q] { v += a * acc }
            if n.has(NoteFlag.staccato) || n.has(NoteFlag.staccatissimo) { v -= 2 }
            v += rng.gauss() * style.velJitter
            // timing
            on += rng.gauss() * style.timeJitter
            // (the learned per-note onset offsets are not applied either: they made even runs uneven)
            if isMelody && !baroque && tune > 0.6 { on -= style.melodyLead }
            if let ids = groups["\(qk)|\(n.hand == .L ? 1 : 0)"], ids.count > 1, arpAt["\(qk)|\(n.hand == .L ? 1 : 0)"] == true {
                let sorted = ids.map { all[$0].pitch }.sorted()
                if let r = sorted.firstIndex(of: n.pitch) { on += Double(r) * style.arpeggioStep }
            }
            // the same key written in two voices (a unison, a shared melody note) is one strike: without this
            // the melody lead / timing jitter split it into a flam a few ms apart (heard as a doubled attack)
            let strikeKey = qk * 128 + n.pitch
            if let prev = strikeOn[strikeKey] { on = prev } else { strikeOn[strikeKey] = on }
            // duration
            let writtenQ = n.dur + (tieExtra[i] ?? 0)
            let legatoHere = inSlur(n.q) || dir.contains("legato") || dir.contains("legatissimo")
            var ratio = legatoHere ? 1.0 : style.detached
            if !legatoHere && dir.contains("staccato") { ratio = 0.5 }
            if !legatoHere && dir.contains("leggiero") { ratio = min(ratio, 0.7) }
            if dir.contains("dolce") { ratio = max(ratio, 0.95) }
            if dir.contains("tenuto") { ratio = 1.0 }
            if baroque && !legatoHere && style.id == "score" { ratio = min(ratio, 0.86) }
            if n.has(NoteFlag.staccato) { ratio = 0.45 }
            if n.has(NoteFlag.staccatissimo) { ratio = 0.3 }
            if n.has(NoteFlag.portato) { ratio = 0.75 }
            if n.has(NoteFlag.tenuto) { ratio = 1.0 }
            var off = time(n.q + writtenQ * ratio)
            if ratio >= 1 && legatoHere {
                // legatissimo: finger legato, each note held well into the next (overlapping), not just joined
                off += dir.contains("legatissimo") ? max(style.legato, 0.03) + 0.06 : style.legato
            }
            if n.has(NoteFlag.fermata) { off = time(n.q + writtenQ) + 0.03 }   // held through the pause (time() includes it)
            off = max(off, on + 0.05)
            guard keep(n) else { continue }
            let vel = clampVel(v)
            // ornaments
            let isTrill = n.has(NoteFlag.trill) || trillStarts.contains(qk) && isMelody
            if isTrill && off - on > 0.2 {
                let up = upper(n)
                let step = 1 / style.trillRate
                var t = on, k = 0
                let stop = off - 0.06
                let startUpper = baroque
                while t < stop - step * 0.5 {
                    let p = (k % 2 == 0) == !startUpper ? n.pitch : up
                    out.append(RenderedNote(noteID: n.id, pitch: p, hand: n.hand, onSec: t, offSec: t + step * 0.9,
                                            velocity: clampVel(Double(vel) - (k == 0 ? 0 : 6) + rng.gauss() * 2), scoreQ: n.scoreQ))
                    t += step; k += 1
                }
                out.append(RenderedNote(noteID: n.id, pitch: n.pitch, hand: n.hand, onSec: t, offSec: max(off, t + 0.08),
                                        velocity: clampVel(Double(vel) - 8), scoreQ: n.scoreQ))
                continue
            }
            if n.has(NoteFlag.prall) || n.has(NoteFlag.mordent) {
                let aux = n.has(NoteFlag.prall) ? upper(n) : lower(n)
                let s = min(0.06, (off - on) / 4)
                out.append(RenderedNote(noteID: n.id, pitch: n.pitch, hand: n.hand, onSec: on, offSec: on + s * 0.9, velocity: vel, scoreQ: n.scoreQ))
                out.append(RenderedNote(noteID: n.id, pitch: aux, hand: n.hand, onSec: on + s, offSec: on + 2 * s * 0.95, velocity: clampVel(Double(vel) - 8), scoreQ: n.scoreQ))
                out.append(RenderedNote(noteID: n.id, pitch: n.pitch, hand: n.hand, onSec: on + 2 * s, offSec: off, velocity: clampVel(Double(vel) - 4), scoreQ: n.scoreQ))
                continue
            }
            if n.has(NoteFlag.turn) && off - on > 0.25 {
                let s = min(0.07, (off - on) / 6)
                let seq = [upper(n), n.pitch, lower(n)]
                for (j, p) in seq.enumerated() {
                    let t = on + Double(j) * s
                    out.append(RenderedNote(noteID: n.id, pitch: p, hand: n.hand, onSec: t, offSec: t + s * 0.95, velocity: clampVel(Double(vel) - Double(j) * 3), scoreQ: n.scoreQ))
                }
                out.append(RenderedNote(noteID: n.id, pitch: n.pitch, hand: n.hand, onSec: on + 3 * s, offSec: off, velocity: clampVel(Double(vel) - 4), scoreQ: n.scoreQ))
                continue
            }
            out.append(RenderedNote(noteID: n.id, pitch: n.pitch, hand: n.hand, onSec: max(0, on), offSec: off, velocity: vel, scoreQ: n.scoreQ))
        }

        // ---- pedal
        var pedals: [PerformedPedal] = []
        var source = "none"
        // a pianist's legato pedal: change with each new bass note (and at least once per bar)
        func harmonyChanges(after a: Double, before b: Double) -> [Double] {
            var changes = Set<Int>()
            var lastBass = -1
            // a note of a broken-chord figure is not a new bass: only the lowest left-hand note from half a beat
            // before to a beat after counts (Rach op.23/5's middle section changed the pedal on every note of its
            // sextuplet arpeggios, so they sounded dry and detached instead of ringing under the melody)
            let lhOnsets = bottomLH.keys.sorted()
            func lowestAround(_ q: Double) -> Int {
                var lo = 999
                for x in lhOnsets where x >= q - 0.5 - 1e-6 && x < q + 1 - 1e-6 { lo = min(lo, bottomLH[x] ?? 999) }
                return lo
            }
            for n in all where n.hand == .L && !n.has(NoteFlag.grace) && !n.has(NoteFlag.tieContinuation) && n.q > a + 0.01 && n.q < b - 0.01 {
                let onBar = barQs.contains(where: { abs($0 - n.q) < 0.01 })
                // a beat that starts on the low point of its figure also changes (Etude 10/12's running bass:
                // pianists change about every 0.8 s, once per bar held the harmonies together)
                let onBeat = abs(n.q - n.q.rounded()) < 0.01 && lhOnsets.allSatisfy { x in x < n.q - 1e-6 || x >= n.q + 1 - 1e-6 || (bottomLH[x] ?? 999) >= n.pitch }
                if bottomLH[n.q] == n.pitch && (onBar || ((n.pitch <= lowestAround(n.q) || onBeat) && n.pitch != lastBass)) {
                    changes.insert(Int((n.q * 96).rounded())); lastBass = n.pitch
                }
            }
            return changes.sorted().map { Double($0) / 96 }
        }
        func addChanges(_ qs: [Double]) {
            for q in qs {
                let at = time(q)
                pedals.append(PerformedPedal(atSec: max(0, at - 0.01 - style.pedalLift), down: false))
                pedals.append(PerformedPedal(atSec: at + 0.07, down: true))
            }
        }
        if style.pedal > 0 {
            if !music.pedal.isEmpty {
                source = "edition"
                let marks = music.pedal.sorted(by: { ($0.q, $0.down ? 1 : 0) < ($1.q, $1.down ? 1 : 0) })
                for (i, p) in marks.enumerated() {
                    let at = time(p.q)
                    if p.down {
                        pedals.append(PerformedPedal(atSec: at + 0.06, down: true))
                        // An encoding sometimes loses the release (La Campanella: one "Ped." held for 45 bars),
                        // which blurs everything and, on the iPad, exhausts the sampler's voices so notes drop out.
                        // A press held longer than two bars is changed with the harmony, as a pianist would.
                        let upQ = marks[(i + 1)...].first(where: { !$0.down })?.q ?? endQ
                        let barLen = barLength(at: p.q)
                        if upQ - p.q > 2 * barLen + 0.01 { addChanges(harmonyChanges(after: p.q, before: upQ)) }
                    } else { pedals.append(PerformedPedal(atSec: max(0, at - 0.01 - style.pedalLift), down: false)) }
                }
                // romantic editions as encoded often leave stretches unmarked where pianists keep pedalling
                // (ASAP: Ballades 1/4 pedal down 84–87% of the time, the encoded marks 39–51%): a gap of more
                // than two bars with no mark gets the harmony pedal, lifted again before the next printed press
                if music.period == .romantic {
                    var gaps: [(Double, Double)] = []
                    var upAt: Double? = 0
                    for p in marks {
                        if p.down { if let u = upAt { gaps.append((u, p.q)) }; upAt = nil } else if upAt == nil { upAt = p.q }
                    }
                    if let u = upAt { gaps.append((u, endQ)) }
                    for (a, b) in gaps where b - a > 2 * barLength(at: a) + 0.01 {
                        // …but not a detached passage the edition leaves dry on purpose (La Campanella's
                        // staccato bells: pianists 66% pedal there, filled it would be 89%)
                        let inGap = all.filter { $0.q >= a && $0.q < b && !$0.has(NoteFlag.grace) }
                        let detached = inGap.filter { $0.has(NoteFlag.staccato) || $0.has(NoteFlag.staccatissimo) }.count
                        if inGap.isEmpty || Double(detached) > 0.2 * Double(inGap.count) { continue }
                        addChanges(harmonyChanges(after: a - 0.01, before: b))
                        if b < endQ { pedals.append(PerformedPedal(atSec: max(0, time(b) - 0.02), down: false)) }
                    }
                }
            } else if music.pedalWithBass || music.period == .romantic {
                source = "auto (bass changes)"
                addChanges(harmonyChanges(after: -1, before: .infinity))
            } else if music.lightPedal {
                // a classical pianist's light pedal: down just after each bass change, up halfway to the next
                source = "auto (light)"
                let qs = harmonyChanges(after: -1, before: .infinity)
                for (k, q) in qs.enumerated() {
                    let a = time(q) + 0.07
                    let next = k + 1 < qs.count ? time(qs[k + 1]) : a + 1
                    pedals.append(PerformedPedal(atSec: a, down: true))
                    // slow music half the span (Pathétique II: pianists 54% down), fast music a short dab
                    // (Rondo alla turca, Pathétique III: 15–20%)
                    let share = baseQPM(q) * style.tempo < 100 ? 0.5 : 0.25
                    pedals.append(PerformedPedal(atSec: max(a + 0.05, a + share * (next - a)), down: false))
                }
            }
        }
        // clean: drop a lift that lands after the press it should precede, keep alternation
        pedals.sort { ($0.atSec, $0.down ? 1 : 0) < ($1.atSec, $1.down ? 1 : 0) }
        var clean: [PerformedPedal] = []
        for p in pedals { if clean.last?.down != p.down || clean.isEmpty { clean.append(p) } }
        while clean.first?.down == false { clean.removeFirst() }
        let lastOff = out.map(\.offSec).max() ?? 0
        if clean.last?.down == true { clean.append(PerformedPedal(atSec: lastOff + 0.4, down: false)) }

        out.sort { ($0.onSec, $0.pitch) < ($1.onSec, $1.pitch) }
        let avgQPM = endQ / max(0.001, time(endQ)) * 60
        var bt: [BarTime] = []
        for b in bars { bt.append(BarTime(sec: time(b.q), bar: b.bar)) }
        return Performance(notes: out, pedals: clean, qpm: avgQPM, duration: max(time(endQ), lastOff) + 0.3,
                           pedalSource: source, barTimes: bt)
    }

    static func clampVel(_ v: Double) -> Int { Int(max(32, min(118, v.rounded()))) }
    static func smooth(_ x: Double) -> Double { let t = max(0, min(1, x)); return t * t * (3 - 2 * t) }
    static func meter(_ ms: [MeterChange], _ q: Double) -> MeterChange {
        var m = ms.first ?? MeterChange(q: 0, num: 4, den: 4)
        for x in ms where x.q <= q + 1e-9 { m = x }
        return m
    }
    /// index of the last element ≤ x in an ascending array
    static func lastIndex(_ xs: [Double], _ x: Double) -> Int? {
        var lo = 0, hi = xs.count - 1, ans: Int? = nil
        while lo <= hi {
            let mid = (lo + hi) / 2
            if xs[mid] <= x + 1e-9 { ans = mid; lo = mid + 1 } else { hi = mid - 1 }
        }
        return ans
    }
}

/// Calibration against real performances (2026-12-09: the app's renders aligned note by note with 168
/// (n)ASAP performances of 18 pieces). Melody lift: top line vs the rest of the chord went from +4…6 to
/// +6…13 (pianists +8…19). Baroque phrase shading: loudness range 3…7 → 10…18 velocity (pianists 13…20).
enum MelodyCal {
    static let lift = 6.0
    static let rhCap = 12.0
    static let baroquePhrase = 3.5
    static let runRate = 11.0           // notes per second in a free (cadenza / ornamental) run
}
