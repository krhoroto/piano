import Foundation
import MoonlightCore

/// One playable piece or movement in 감상.
struct ListenItem: Identifiable, Hashable {
    let id: String               // score key: Notation/<id> (Moonlight) or Library/<id>
    let title: String            // as listed ("1악장 · Adagio sostenuto", "1번 다장조 전주곡 BWV 846")
    let fullTitle: String        // for the header ("월광 소나타 1악장 …")
    let composer: String
    let collection: String
    let order: Int
    let durationHint: Double?
    let entry: LibraryEntry?     // nil for the Moonlight movements (their data is in ScoreAsset)
    var fileURL: URL? = nil      // a MIDI file the user imported (내 파일): played as recorded, no score
    var isMoonlight: Bool { entry == nil && fileURL == nil }
    var isImported: Bool { fileURL != nil }
}

struct ListenCollection: Identifiable, Hashable {
    let id: String               // collection name
    let composer: String
    let items: [ListenItem]
}

/// The listening library: the three Moonlight movements plus Resources/Library (tools/library, ADR-007).
struct ListeningLibrary {
    let collections: [ListenCollection]
    var items: [ListenItem] { collections.flatMap(\.items) }

    static let collectionOrder = ["내 파일", "베토벤 월광 소나타", "베토벤 비창 소나타", "베토벤 소품", "쇼팽 녹턴", "쇼팽 발라드", "쇼팽 소품", "슈만", "리스트", "브람스", "슈베르트", "라흐마니노프", "드뷔시", "사티", "모차르트", "조플린 래그타임", "바흐 평균율 1권"]

    static func load(scores: [String: ScoreAsset]) -> ListeningLibrary {
        var items: [ListenItem] = []
        let heads = ["moonlight_1": ("1악장", "Adagio sostenuto", 330.0), "moonlight_2": ("2악장", "Allegretto", 140.0), "moonlight_3": ("3악장", "Presto agitato", 420.0)]
        for (i, id) in ["moonlight_1", "moonlight_2", "moonlight_3"].enumerated() where scores[id] != nil {
            let h = heads[id]!
            items.append(ListenItem(id: id, title: "\(h.0) · \(h.1)", fullTitle: "월광 소나타 \(h.0) · \(h.1)", composer: "베토벤",
                                    collection: "베토벤 월광 소나타", order: i + 1, durationHint: nil, entry: nil))
        }
        if let url = Bundle.main.url(forResource: "manifest", withExtension: "json", subdirectory: "Library"),
           let d = try? Data(contentsOf: url), let m = try? JSONDecoder().decode(LibraryManifest.self, from: d) {
            for e in m.pieces {
                var short = e.title
                for prefix in ["평균율 1권 ", "비창 소나타 "] where short.hasPrefix(prefix) { short = String(short.dropFirst(prefix.count)) }
                let coll = e.collection
                items.append(ListenItem(id: e.id, title: short, fullTitle: e.title, composer: e.composer, collection: coll,
                                        order: e.order, durationHint: e.durationHintSec, entry: e))
            }
        }
        for (k, f) in ImportedMIDI.list().enumerated() {
            items.append(ListenItem(id: "import:" + f.lastPathComponent, title: ImportedMIDI.displayName(f), fullTitle: ImportedMIDI.displayName(f),
                                    composer: "내 파일", collection: "내 파일", order: k, durationHint: nil, entry: nil, fileURL: f))
        }
        let grouped = Dictionary(grouping: items, by: \.collection)
        let names = grouped.keys.sorted { a, b in
            (collectionOrder.firstIndex(of: a) ?? 99, a) < (collectionOrder.firstIndex(of: b) ?? 99, b)
        }
        return ListeningLibrary(collections: names.map { n in
            let its = grouped[n]!.sorted { ($0.order, $0.id) < ($1.order, $1.id) }
            return ListenCollection(id: n, composer: its.first?.composer ?? "", items: its)
        })
    }

    func item(_ id: String) -> ListenItem? { items.first { $0.id == id } }

    /// The next piece across the whole library (전곡 자동 재생: collection after collection), nil at the end.
    func next(after id: String, wholeLibrary: Bool) -> ListenItem? {
        guard wholeLibrary else { return next(after: id) }
        let all = items
        guard let i = all.firstIndex(where: { $0.id == id }), i + 1 < all.count else { return nil }
        return all[i + 1]
    }
    func previous(before id: String, wholeLibrary: Bool) -> ListenItem? {
        guard wholeLibrary else { return previous(before: id) }
        let all = items
        guard let i = all.firstIndex(where: { $0.id == id }), i > 0 else { return nil }
        return all[i - 1]
    }

    /// The next piece/movement in the same collection (auto-advance), nil at the end.
    func next(after id: String) -> ListenItem? {
        guard let c = collections.first(where: { $0.items.contains { $0.id == id } }),
              let i = c.items.firstIndex(where: { $0.id == id }), i + 1 < c.items.count else { return nil }
        return c.items[i + 1]
    }
    func previous(before id: String) -> ListenItem? {
        guard let c = collections.first(where: { $0.items.contains { $0.id == id } }),
              let i = c.items.firstIndex(where: { $0.id == id }), i > 0 else { return nil }
        return c.items[i - 1]
    }

    /// Notes + markings for the expressive renderer.
    static func music(for item: ListenItem, scores: [String: ScoreAsset]) -> PlayableMusic? {
        if item.isImported { return nil }
        if item.isMoonlight {
            guard let a = scores[item.id] else { return nil }
            let marks = Bundle.main.url(forResource: "marks", withExtension: "json", subdirectory: "Notation/\(item.id)")
                .flatMap { try? Data(contentsOf: $0) }
            return PlayableMusic.movement(a, marks: marks, qpm: PerformanceBuilder.concertQPM(a.movement))
        }
        guard let url = Bundle.main.url(forResource: "piece", withExtension: "json", subdirectory: "Library/\(item.id)"),
              let d = try? Data(contentsOf: url) else { return nil }
        return try? PlayableMusic.library(d)
    }
}

/// MIDI files the user imports into 감상. They stay in the app's Documents/Imported folder on this
/// iPad only — never uploaded, never bundled (copyrighted music such as film or anime scores).
enum ImportedMIDI {
    static var folder: URL {
        let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("Imported", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    static func list() -> [URL] {
        let fs = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.creationDateKey])) ?? []
        return fs.filter { ["mid", "midi", "smf", "kar"].contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }
    static func displayName(_ url: URL) -> String { url.deletingPathExtension().lastPathComponent }

    /// Copies a picked file in (checking it is a readable MIDI first). Returns the stored URL.
    static func add(_ picked: URL) throws -> URL {
        let scoped = picked.startAccessingSecurityScopedResource()
        defer { if scoped { picked.stopAccessingSecurityScopedResource() } }
        let data = try Data(contentsOf: picked)
        _ = try MIDIFileReader.performance(data)
        var dest = folder.appendingPathComponent(picked.lastPathComponent)
        var n = 2
        while FileManager.default.fileExists(atPath: dest.path) {
            dest = folder.appendingPathComponent("\(picked.deletingPathExtension().lastPathComponent) \(n).\(picked.pathExtension)"); n += 1
        }
        try data.write(to: dest)
        return dest
    }
    static func remove(_ url: URL) { try? FileManager.default.removeItem(at: url) }
}
