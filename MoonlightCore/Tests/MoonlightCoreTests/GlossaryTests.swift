import XCTest
@testable import MoonlightCore

/// Every marking engraved in the app's scores can be tapped and explained (Fixtures/marking_keys.txt is
/// the list of distinct SVG data-k values, regenerated with the library).
final class GlossaryTests: XCTestCase {
    func testEveryEngravedMarkingHasAnExplanation() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "marking_keys", withExtension: "txt", subdirectory: "Fixtures")
                                ?? Bundle.module.url(forResource: "marking_keys", withExtension: "txt"))
        let keys = try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map(String.init)
        XCTAssertGreaterThan(keys.count, 100)
        var vague: [String] = []
        for k in keys where k != "text:" {
            let e = try XCTUnwrap(MarkingGlossary.explain(k), k)
            XCTAssertFalse(e.meaning.isEmpty, k)
            if e.meaning.hasPrefix("악보에 적힌 지시어") || e.meaning.contains("사전에 없는 말") { vague.append(k) }
        }
        print("untranslated:", vague)
        XCTAssertLessThanOrEqual(vague.count, 3, "untranslated: \(vague)")
    }

    func testCommonMarkings() {
        XCTAssertEqual(MarkingGlossary.explain("dyn:pp")?.meaning, "매우 여리게")
        XCTAssertEqual(MarkingGlossary.explain("art:staccato")?.meaning, "음을 짧게 끊어서")
        XCTAssertTrue(MarkingGlossary.explain("text:poco rallent.")!.meaning.contains("점점 느리게"))
        XCTAssertTrue(MarkingGlossary.explain("tempo:Adagio sostenuto")!.meaning.contains("느리게"))
        XCTAssertTrue(MarkingGlossary.explain("text:Si deve suonare tutto questo pezzo delicatissimamente e senza sordini")!.meaning.contains("페달"))
        XCTAssertEqual(MarkingGlossary.explain("time:6/8")?.name, "6/8 박자")
        XCTAssertTrue(MarkingGlossary.explain("finger:5 - 4")!.howTo!.contains("손가락을 바꿔요"))
        XCTAssertNil(MarkingGlossary.explain("text:"))
    }
}
