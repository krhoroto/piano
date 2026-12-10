import Foundation

/// Exact rational number in quarter-note units (score time).
public struct Rational: Hashable, Comparable, Codable, CustomStringConvertible {
    public let num: Int
    public let den: Int

    public init(_ num: Int, _ den: Int = 1) {
        precondition(den != 0, "denominator 0")
        let g = Rational.gcd(abs(num), abs(den))
        let s = den < 0 ? -1 : 1
        self.num = s * num / max(g, 1)
        self.den = s * den / max(g, 1)
    }

    public init?(string: String) {
        let parts = string.split(separator: "/")
        guard let n = Int(parts[0]) else { return nil }
        let d = parts.count > 1 ? Int(parts[1]) ?? 1 : 1
        self.init(n, d)
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        let s = try c.decode(String.self)
        guard let r = Rational(string: s) else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "bad rational \(s)")
        }
        self = r
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(description)
    }

    static func gcd(_ a: Int, _ b: Int) -> Int { b == 0 ? a : gcd(b, a % b) }
    public var double: Double { Double(num) / Double(den) }
    public var description: String { "\(num)/\(den)" }
    public static func < (l: Rational, r: Rational) -> Bool { l.num * r.den < r.num * l.den }
    public static func + (l: Rational, r: Rational) -> Rational { Rational(l.num * r.den + r.num * l.den, l.den * r.den) }
    public static func - (l: Rational, r: Rational) -> Rational { Rational(l.num * r.den - r.num * l.den, l.den * r.den) }
    public static let zero = Rational(0)
}

public enum Hand: String, Codable, CaseIterable { case R, L }
public enum HandSelection: String, Codable, CaseIterable { case right, left, both }

/// Beat unit for tempo display. Internally everything is converted to qpm.
public enum BeatUnit: String, Codable, CaseIterable {
    case quarter, half, dottedQuarter, eighth, dottedHalf
    public var quarters: Double {
        switch self {
        case .quarter: return 1
        case .half: return 2
        case .dottedQuarter: return 1.5
        case .eighth: return 0.5
        case .dottedHalf: return 3
        }
    }
    public func toQPM(_ bpm: Double) -> Double { bpm * quarters }
    public func fromQPM(_ qpm: Double) -> Double { qpm / quarters }
    public var labelKo: String {
        switch self {
        case .quarter: return "♩"
        case .half: return "2분음표"
        case .dottedQuarter: return "♩."
        case .eighth: return "♪"
        case .dottedHalf: return "점2분음표"
        }
    }
}

public struct ScoreNote: Codable, Hashable, Identifiable {
    public let id: String
    public let measure: Int
    public let onset: Rational
    public let offsetInMeasure: Rational
    public let duration: Rational
    public let pitch: Int
    public let staff: String
    public let voice: String
    public let hand: Hand?
    public let handProvenance: String
    public let grace: Bool
    public let tieContinuation: Bool
    public let tieStart: Bool
    public let finger: Int?
    public let fingerText: String?
    public let fingerProvenance: String?
    /// True when the finger number is printed in the score shown on screen (edition fingering);
    /// false for the app's own suggestion (same figure as a printed one, other scores, or computed).
    public var fingerIsPrinted: Bool { fingerProvenance?.hasPrefix("edition") == true }
    public let articulations: [String]
    public let dynamics: [String]
    public let source: String
    public let measureVerified: Bool

    public init(id: String, measure: Int, onset: Rational, duration: Rational, pitch: Int, staff: String = "up",
                voice: String = "v", hand: Hand? = .R, grace: Bool = false, tieContinuation: Bool = false,
                finger: Int? = nil, articulations: [String] = [], measureVerified: Bool = true) {
        self.id = id; self.measure = measure; self.onset = onset; self.offsetInMeasure = .zero
        self.duration = duration; self.pitch = pitch; self.staff = staff; self.voice = voice; self.hand = hand
        self.handProvenance = hand == nil ? "ambiguous_cross_staff" : "home_staff"; self.grace = grace
        self.tieContinuation = tieContinuation; self.tieStart = false; self.finger = finger; self.fingerText = nil
        self.fingerProvenance = finger == nil ? nil : "test"; self.articulations = articulations; self.dynamics = []
        self.source = "test"; self.measureVerified = measureVerified
    }

    /// Notes that require a new key press: no grace (scored separately / excluded), no tie continuation.
    public var isScorableOnset: Bool { !grace && !tieContinuation }
}

public enum VerificationStatus: String, Codable { case notes_verified, pending, verified }

public struct Phrase: Codable, Hashable, Identifiable {
    public let id: String
    public let scoreID: String
    public let measures: [Int]
    public let kind: String
    public let occurrencePolicy: String
    public let noteIDs: [String]
    public var skillIDs: [String]
    public let boundary: String
    public let targetTempo: Double?
    public let beatUnit: BeatUnit
    public let fingeringStatus: String
    public let verificationStatus: VerificationStatus
    public let neighborIDs: [String]

    public var isLessonEligible: Bool { verificationStatus != .pending }
    public var measureRangeLabel: String { measures.first == measures.last ? "m.\(measures[0])" : "m.\(measures[0])–\(measures[1])" }
}

public struct ScoreVerification: Codable, Hashable {
    public let method: String
    public let verifiedMeasures: Int
    public let totalMeasures: Int
    public let pendingMeasures: [Int]
}

public struct ScoreAsset: Codable, Identifiable {
    public let schema_version: Int
    public let id: String
    public let composer: String
    public let work: String
    public let movement: String
    public let tempoText: String
    public let timeSignature: String
    public let beatUnit: BeatUnit
    public let pickup: Rational?
    public let measureLength: Rational
    public let measureCount: Int
    public let edition: String
    public let sourceID: String
    public let sourceURL: String
    public let sourceFile: String
    public let sourceSHA256: String
    public let license: String
    public let attribution: String
    public let parserVersion: String
    public let verification: ScoreVerification
    public let verificationStatus: String
    public let performanceSegments: [[Rational]]
    public let pedal: [PedalMark]?
    public let notes: [ScoreNote]
    public let phrases: [Phrase]

    public func notes(for phrase: Phrase) -> [ScoreNote] {
        let ids = Set(phrase.noteIDs)
        return notes.filter { ids.contains($0.id) }
    }

    public func onsetOfMeasure(_ m: Int) -> Rational {
        let pick = pickup ?? .zero
        if m == 0 { return .zero }
        return pick + Rational(measureLength.num * (m - 1), measureLength.den)
    }
}

/// One chord / onset group the player must strike together.
public struct ExpectedGroup: Hashable {
    public let index: Int
    public let onset: Rational      // score time relative to exercise start (quarters)
    public let noteIDs: [String]
    public let pitches: [Int]       // sorted, unique
    public let hands: [Hand?]
}

public struct Exercise: Hashable {
    public let id: String
    public let parentPhraseID: String
    public let protocolID: String?
    public let hand: HandSelection
    public let groups: [ExpectedGroup]
    /// notes excluded from scoring (e.g. ambiguous hand in single-hand mode, grace notes)
    public let excludedNoteIDs: [String]
    public let variant: String

    public var expectedNoteCount: Int { groups.reduce(0) { $0 + $1.pitches.count } }
}

public enum ExerciseBuilder {
    /// Builds onset groups for a phrase. Rules (spec §5):
    ///  - tie continuations never require a re-strike
    ///  - grace notes are excluded from scoring (allowed but not required)
    ///  - single-hand mode never requires the other hand; ambiguous-hand notes are excluded, not marked wrong
    public static func build(notes: [ScoreNote], phraseID: String, hand: HandSelection,
                             protocolID: String? = nil, variant: String = "original") -> Exercise {
        var excluded: [String] = []
        var playable: [ScoreNote] = []
        for n in notes {
            if !n.isScorableOnset { if n.grace { excluded.append(n.id) }; continue }
            switch hand {
            case .both: playable.append(n)
            case .right, .left:
                let want: Hand = hand == .right ? .R : .L
                if n.hand == want { playable.append(n) } else if n.hand == nil { excluded.append(n.id) }
            }
        }
        let start = notes.map(\.onset).min() ?? .zero
        let byOnset = Dictionary(grouping: playable, by: { $0.onset })
        let groups = byOnset.keys.sorted().enumerated().map { (i, on) -> ExpectedGroup in
            let ns = byOnset[on]!.sorted { $0.pitch < $1.pitch }
            var seen = Set<Int>(); var pitches: [Int] = []; var ids: [String] = []; var hands: [Hand?] = []
            for n in ns where !seen.contains(n.pitch) { seen.insert(n.pitch); pitches.append(n.pitch); ids.append(n.id); hands.append(n.hand) }
            return ExpectedGroup(index: i, onset: on - start, noteIDs: ids, pitches: pitches, hands: hands)
        }
        return Exercise(id: "\(phraseID).\(hand.rawValue).\(variant)", parentPhraseID: phraseID, protocolID: protocolID,
                        hand: hand, groups: groups, excludedNoteIDs: excluded, variant: variant)
    }
}

public enum ScoreLibrary {
    public static func loadBundled(_ id: String) throws -> ScoreAsset {
        guard let url = Bundle.module.url(forResource: id, withExtension: "json", subdirectory: "Scores")
                ?? Bundle.module.url(forResource: id, withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode(ScoreAsset.self, from: Data(contentsOf: url))
    }

    public static func bundledData(_ name: String) throws -> Data {
        guard let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Data")
                ?? Bundle.module.url(forResource: name, withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try Data(contentsOf: url)
    }
}
