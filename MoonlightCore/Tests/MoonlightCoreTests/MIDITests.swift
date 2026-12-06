import XCTest
@testable import MoonlightCore

/// T02: note on/off, velocity 0, chords, pedals, running status, split packets, UMP.
final class MIDITests: XCTestCase {
    func testVelocityZeroIsNoteOffAndRunningStatus() {
        var p = MIDI1StreamParser(sourceID: 7)
        let ev = p.feed([0x90, 60, 100, 64, 90, 60, 0], timestampNs: 1)   // running status: on 60, on 64, on 60 v0
        XCTAssertEqual(ev.map(\.type), [.noteOn, .noteOn, .noteOff])
        XCTAssertEqual(ev.map { $0.pitch! }, [60, 64, 60])
        XCTAssertEqual(ev[0].sourceID, 7)
    }

    func testSplitPacketsAndRealtimeInterleaved() {
        var p = MIDI1StreamParser()
        XCTAssertTrue(p.feed([0x90, 60], timestampNs: 1).isEmpty)
        let ev = p.feed([0xF8, 100, 0xFE], timestampNs: 2)  // clock + active sensing in the middle
        XCTAssertEqual(ev.count, 1); XCTAssertEqual(ev[0].velocity, 100)
    }

    func testSysExSkippedAndCC() {
        var p = MIDI1StreamParser()
        let ev = p.feed([0xF0, 0x43, 0x10, 0x4C, 0xF7, 0xB0, 64, 127, 0xB0, 67, 40], timestampNs: 3)
        XCTAssertEqual(ev.count, 2)
        XCTAssertEqual(ev[0].controller, 64); XCTAssertEqual(ev[0].value, 127)
        XCTAssertEqual(ev[1].controller, 67); XCTAssertEqual(ev[1].value, 40)   // continuous value preserved
    }

    func testUMPConversion() {
        XCTAssertEqual(MIDI1StreamParser.bytes(fromUMP: 0x2090_3C64), [0x90, 0x3C, 0x64])
        XCTAssertNil(MIDI1StreamParser.bytes(fromUMP: 0x4090_3C64))
    }

    func testSustainSeparatesReleaseFromSoundingEndAndNoStuckNotes() {
        var k = KeyStateTracker()
        k.apply(.cc(64, 127, at: 0))
        k.apply(.noteOn(60, at: 0.1)); k.apply(.noteOff(60, at: 0.3))
        XCTAssertTrue(k.held.isEmpty); XCTAssertEqual(k.sustained, [60])
        k.apply(.cc(64, 0, at: 1.0))
        XCTAssertEqual(k.completed.count, 1)
        XCTAssertEqual(k.completed[0].releaseNs, 300_000_000); XCTAssertEqual(k.completed[0].soundingEndNs, 1_000_000_000)
        // overlapping note-on on the same key, then disconnect → all notes off
        k.apply(.noteOn(62, at: 2)); k.apply(.noteOn(62, at: 2.1)); k.allNotesOff(at: 3_000_000_000)
        XCTAssertTrue(k.stuckKeys.isEmpty)
        XCTAssertEqual(k.completed.filter { $0.pitch == 62 }.count, 2)
    }

    func testChordEventsAllArrive() {
        var p = MIDI1StreamParser()
        let ev = p.feed([0x90, 48, 80, 52, 80, 55, 80], timestampNs: 10)
        XCTAssertEqual(Set(ev.map { Int($0.pitch!) }), [48, 52, 55])
    }
}

/// T01 (logic part only — the physical 10x replug test is NOT RUN without hardware).
final class ConnectionTests: XCTestCase {
    let ydp = MIDISourceInfo(uniqueID: 11, name: "Digital Piano")
    func testVerifiedOnlyAfterHardwareNote() {
        var c = ConnectionMonitor()
        let r = c.scan([ydp, ydp])                      // duplicate endpoint listing
        XCTAssertEqual(r.connect, [ydp]); XCTAssertEqual(c.state, .detected)
        c.received(.noteOn(60, at: 0, origin: .demo)); XCTAssertEqual(c.state, .detected)
        var e = MIDIEventRecord.noteOn(60, at: 0, origin: .hardware); e.sourceID = 11
        c.received(e); XCTAssertEqual(c.state, .verified)
    }

    func testReplugTenTimesNoDuplicateConnections() {
        var c = ConnectionMonitor()
        var totalConnects = 0
        for _ in 0..<10 {
            totalConnects += c.scan([ydp]).connect.count
            XCTAssertEqual(c.connected, [11])
            XCTAssertEqual(c.scan([ydp]).connect.count, 0)   // rescan while connected: no duplicate
            _ = c.scan([]); XCTAssertEqual(c.state, .disconnected)
        }
        XCTAssertEqual(totalConnects, 10)
    }

    func testMultipleDevicesNeedsOneChoiceThenRemembers() {
        var c = ConnectionMonitor()
        let other = MIDISourceInfo(uniqueID: 20, name: "USB Keyboard")
        let other2 = MIDISourceInfo(uniqueID: 21, name: "Network Session 1")
        _ = c.scan([other, other2]); XCTAssertTrue(c.needsUserChoice)
        c.choose(other2); XCTAssertEqual(c.scan([other, other2]).connect, [other2])
        // Yamaha-looking device is auto-selected among non-pianos
        var c2 = ConnectionMonitor(); _ = c2.scan([other2, ydp]); XCTAssertEqual(c2.selected, ydp)
    }

    func testSilenceDoesNotMeanDisconnected() {
        var c = ConnectionMonitor(); _ = c.scan([ydp])
        var e = MIDIEventRecord.noteOn(60, at: 0, origin: .hardware); e.sourceID = 11; c.received(e)
        _ = c.scan([ydp])   // rescan after a long silence
        XCTAssertEqual(c.state, .verified)
    }
}

/// 감상 → 내 파일: a MIDI file the user brings (copyrighted music is never bundled).
final class MIDIFileReaderTests: XCTestCase {
    func testTwoTrackFileWithTempoChangeAndPedal() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "import_test", withExtension: "mid", subdirectory: "Fixtures"))
        let (p, s) = try MIDIFileReader.performance(Data(contentsOf: url))
        XCTAssertEqual(s.tracks, 2); XCTAssertEqual(s.notes, 9); XCTAssertEqual(s.title, "Test Song")
        let r = p.notes.filter { $0.hand == .R }, l = p.notes.filter { $0.hand == .L }
        XCTAssertEqual(r.count, 6); XCTAssertEqual(l.count, 3)
        // 120 bpm for 3 beats, then 60 bpm: the 4th right-hand note starts at 1.5 s, the 5th at 2.5 s
        XCTAssertEqual(r[3].onSec, 1.5, accuracy: 0.001); XCTAssertEqual(r[4].onSec, 2.5, accuracy: 0.001)
        XCTAssertEqual(p.pedals.first?.down, true); XCTAssertEqual(p.pedals.count, 2)
        XCTAssertEqual(p.barTimes.first?.bar, 1); XCTAssertEqual(p.barTimes[1].sec, 1.5, accuracy: 0.001)   // 3/4 bars
        let left = try MIDIFileReader.performance(Data(contentsOf: url), hand: .left).0
        XCTAssertEqual(left.notes.count, 3)
        let slow = try MIDIFileReader.performance(Data(contentsOf: url), speed: 0.5).0
        XCTAssertEqual(slow.duration, (p.duration - 0.5) * 2 + 0.5, accuracy: 0.01)
    }

    func testRejectsNonMIDI() {
        XCTAssertThrowsError(try MIDIFileReader.performance(Data("hello".utf8)))
    }
}
