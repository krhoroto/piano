import Foundation

/// Reads a Standard MIDI File (format 0 or 1) the user imports themselves (감상 → 내 파일).
/// Pieces still under copyright (film/anime music, modern composers) are never bundled with the app;
/// a file the user brings stays on their iPad and is played as recorded: its own timing, velocities
/// and sustain pedal. Hands are guessed (track names/order for two-track files, else a pitch split).
public enum MIDIFileReader {
    public enum ReadError: Error, Equatable { case notMIDI, unsupported(String), empty }

    public struct Summary: Equatable {
        public let tracks: Int
        public let notes: Int
        public let duration: Double
        public let title: String?
    }

    /// The file as a Performance (seconds), ready for PlaybackEngine and the piano roll.
    public static func performance(_ data: Data, speed: Double = 1, hand: HandSelection = .both) throws -> (Performance, Summary) {
        let f = try parse(data)
        // tempo map (ticks -> seconds)
        let tempos = f.tempos.sorted { $0.tick < $1.tick }
        var segs: [(tick: Int, sec: Double, usPerQ: Double)] = [(0, 0, 500_000)]
        for t in tempos {
            let last = segs[segs.count - 1]
            let sec = last.sec + Double(t.tick - last.tick) / Double(f.tpq) * last.usPerQ / 1e6
            if t.tick == last.tick { segs[segs.count - 1] = (t.tick, last.sec, Double(t.usPerQ)) }
            else { segs.append((t.tick, sec, Double(t.usPerQ))) }
        }
        func sec(_ tick: Int) -> Double {
            var lo = 0, hi = segs.count - 1
            while lo < hi { let m = (lo + hi + 1) / 2; if segs[m].tick <= tick { lo = m } else { hi = m - 1 } }
            let s = segs[lo]
            return (s.sec + Double(tick - s.tick) / Double(f.tpq) * s.usPerQ / 1e6) / speed
        }
        // hands
        let noteTracks = Array(Set(f.notes.map(\.track))).sorted()
        func handOf(_ n: RawNote) -> Hand {
            if noteTracks.count == 2 {
                let name = (f.trackNames[n.track] ?? "").lowercased()
                if name.contains("left") || name.contains("왼") || name.contains("lh") || name.contains("bass") { return .L }
                if name.contains("right") || name.contains("오른") || name.contains("rh") { return .R }
                return n.track == noteTracks[0] ? .R : .L
            }
            return n.pitch >= 60 ? .R : .L
        }
        var notes: [RenderedNote] = []
        for (k, n) in f.notes.enumerated() {
            let h = handOf(n)
            if hand == .left && h != .L { continue }
            if hand == .right && h != .R { continue }
            let on = sec(n.on), off = max(sec(n.off), on + 0.03)
            notes.append(RenderedNote(noteID: "m\(k)", pitch: n.pitch, hand: h, onSec: on, offSec: off,
                                      velocity: max(1, min(127, n.velocity)), scoreQ: Double(n.on) / Double(f.tpq)))
        }
        guard !notes.isEmpty else { throw ReadError.empty }
        notes.sort { ($0.onSec, $0.pitch) < ($1.onSec, $1.pitch) }
        var pedals: [PerformedPedal] = []
        for p in f.pedal.sorted(by: { $0.tick < $1.tick }) {
            let down = p.value >= 64
            if pedals.last?.down != down { pedals.append(PerformedPedal(atSec: sec(p.tick), down: down)) }
        }
        while pedals.first?.down == false { pedals.removeFirst() }
        // bars from the time signatures
        let sigs = f.meters.isEmpty ? [(tick: 0, num: 4, den: 4)] : f.meters.sorted { $0.tick < $1.tick }
        let lastTick = f.notes.map(\.off).max() ?? 0
        var bars: [BarTime] = []
        var tick = 0, bar = 1, si = 0
        while tick <= lastTick && bars.count < 5000 {
            while si + 1 < sigs.count && sigs[si + 1].tick <= tick { si += 1 }
            bars.append(BarTime(sec: sec(tick), bar: bar))
            tick += max(1, f.tpq * 4 * sigs[si].num / max(1, sigs[si].den))
            bar += 1
        }
        let end = notes.map(\.offSec).max() ?? 0
        if pedals.last?.down == true { pedals.append(PerformedPedal(atSec: end + 0.3, down: false)) }
        let firstUS = Double(tempos.first(where: { $0.tick == 0 })?.usPerQ ?? 500_000)
        var p = Performance(notes: notes, pedals: pedals, qpm: 60e6 / firstUS * speed, duration: end + 0.5,
                            pedalSource: pedals.isEmpty ? "none" : "file")
        p.barTimes = bars
        return (p, Summary(tracks: noteTracks.count, notes: f.notes.count, duration: end, title: f.title))
    }

    // MARK: - SMF parsing

    struct RawNote { let track: Int; let channel: Int; let pitch: Int; let velocity: Int; let on: Int; var off: Int }
    struct File {
        var tpq = 480
        var notes: [RawNote] = []
        var tempos: [(tick: Int, usPerQ: Int)] = []
        var meters: [(tick: Int, num: Int, den: Int)] = []
        var pedal: [(tick: Int, value: Int)] = []
        var trackNames: [Int: String] = [:]
        var title: String?
    }

    static func parse(_ data: Data) throws -> File {
        let b = [UInt8](data)
        var i = 0
        func u32() throws -> Int { guard i + 4 <= b.count else { throw ReadError.notMIDI }; defer { i += 4 }; return Int(b[i]) << 24 | Int(b[i+1]) << 16 | Int(b[i+2]) << 8 | Int(b[i+3]) }
        func u16() throws -> Int { guard i + 2 <= b.count else { throw ReadError.notMIDI }; defer { i += 2 }; return Int(b[i]) << 8 | Int(b[i+1]) }
        guard b.count >= 14, b[0] == 0x4D, b[1] == 0x54, b[2] == 0x68, b[3] == 0x64 else { throw ReadError.notMIDI }   // MThd
        i = 4
        let hlen = try u32()
        let format = try u16(), ntracks = try u16(), division = try u16()
        i = 8 + hlen
        guard format <= 1 else { throw ReadError.unsupported("format \(format)") }
        guard division & 0x8000 == 0, division > 0 else { throw ReadError.unsupported("SMPTE time") }
        var f = File(); f.tpq = division
        for t in 0..<ntracks {
            guard i + 8 <= b.count else { break }
            let isTrack = b[i] == 0x4D && b[i+1] == 0x54 && b[i+2] == 0x72 && b[i+3] == 0x6B   // MTrk
            i += 4
            let len = try u32()
            let end = min(b.count, i + len)
            if !isTrack { i = end; continue }
            var tick = 0, status: UInt8 = 0
            var open: [Int: [RawNote]] = [:]                 // channel*128+pitch -> stack
            func vlq() -> Int { var v = 0; while i < end { let c = b[i]; i += 1; v = v << 7 | Int(c & 0x7F); if c & 0x80 == 0 { break } }; return v }
            while i < end {
                tick += vlq()
                guard i < end else { break }
                var st = b[i]
                if st & 0x80 != 0 { i += 1; if st < 0xF0 { status = st } } else { st = status }   // running status
                if st == 0xFF {
                    guard i < end else { break }
                    let type = b[i]; i += 1
                    let l = vlq(); let s = i; i = min(end, i + l)
                    let body = Array(b[s..<i])
                    switch type {
                    case 0x51 where body.count == 3: f.tempos.append((tick, Int(body[0]) << 16 | Int(body[1]) << 8 | Int(body[2])))
                    case 0x58 where body.count >= 2: f.meters.append((tick, Int(body[0]), 1 << Int(min(body[1], 6))))
                    case 0x03:
                        let name = String(decoding: body, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
                        f.trackNames[t] = name
                        if t == 0 && !name.isEmpty { f.title = name }
                    default: break
                    }
                } else if st == 0xF0 || st == 0xF7 {
                    let l = vlq(); i = min(end, i + l)
                } else {
                    let kind = st & 0xF0, ch = Int(st & 0x0F)
                    let n1 = kind == 0xC0 || kind == 0xD0 ? 1 : 2
                    guard i + n1 <= end else { break }
                    let d1 = Int(b[i]), d2 = n1 == 2 ? Int(b[i+1]) : 0
                    i += n1
                    if ch == 9 { continue }                       // drums
                    let key = ch * 128 + d1
                    if kind == 0x90 && d2 > 0 {
                        open[key, default: []].append(RawNote(track: t, channel: ch, pitch: d1, velocity: d2, on: tick, off: tick))
                    } else if kind == 0x80 || (kind == 0x90 && d2 == 0) {
                        if var s = open[key], !s.isEmpty { var n = s.removeFirst(); n.off = tick; f.notes.append(n); open[key] = s }
                    } else if kind == 0xB0 && d1 == 64 {
                        f.pedal.append((tick, d2))
                    }
                }
            }
            for (_, s) in open { for var n in s { n.off = max(n.on + f.tpq / 4, tick); f.notes.append(n) } }
            i = end
        }
        f.notes = f.notes.filter { $0.pitch >= 21 && $0.pitch <= 108 }
        guard !f.notes.isEmpty else { throw ReadError.empty }
        return f
    }
}
