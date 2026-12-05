import Foundation

// MARK: - Activity time (spec §3.7)

/// Counts real playing time from hardware MIDI only. Gaps ≤ maxGap between key events count as
/// playing; after `idleTimeout` without input the tracker is idle. Demo/test events never count.
public struct ActivityTracker {
    public var maxGap: Double = 10
    public var idleTimeout: Double = 30
    /// long notes / intended rests: credit at most this much after the last event of a burst
    public var tailCredit: Double = 2
    public private(set) var activeSeconds: Double = 0
    private var lastEventTime: Double?

    public init() {}

    public mutating func ingest(_ e: MIDIEventRecord) {
        guard e.origin == .hardware else { return }
        guard e.type == .noteOn || e.type == .noteOff || (e.type == .controlChange && e.controller == 64) else { return }
        let t = e.seconds
        if let last = lastEventTime {
            let gap = t - last
            if gap > 0 && gap <= maxGap { activeSeconds += gap }
            else if gap > maxGap { activeSeconds += min(tailCredit, gap) }
        }
        lastEventTime = t
    }

    public func isIdle(now: Double) -> Bool { lastEventTime.map { now - $0 >= idleTimeout } ?? true }
}

// MARK: - Day logs and streak

public struct DayLog: Codable, Hashable {
    public var localDate: String          // yyyy-MM-dd in the user's zone at session start
    public var timeZoneID: String
    public var activeSeconds: Double
    public var wallSeconds: Double
    public var frozen: Bool
    public var sessions: [SessionRecord]
    public init(localDate: String, timeZoneID: String) { self.localDate = localDate; self.timeZoneID = timeZoneID; activeSeconds = 0; wallSeconds = 0; frozen = false; sessions = [] }
    public var countsAsPractice: Bool { activeSeconds >= StreakRules.minimumSeconds }
    public var metGoal: Bool { activeSeconds >= StreakRules.goalSeconds }
}

public struct SessionRecord: Codable, Hashable {
    public var id: String
    public var startUTC: Date
    public var endUTC: Date
    public var localDate: String
    public var timeZoneID: String
    public var activeSeconds: Double
    public var wallSeconds: Double
    public var rating: Int?
    public init(id: String, startUTC: Date, endUTC: Date, localDate: String, timeZoneID: String, activeSeconds: Double, wallSeconds: Double, rating: Int? = nil) {
        self.id = id; self.startUTC = startUTC; self.endUTC = endUTC; self.localDate = localDate; self.timeZoneID = timeZoneID
        self.activeSeconds = activeSeconds; self.wallSeconds = wallSeconds; self.rating = rating
    }
}

public enum StreakRules {
    public static var minimumSeconds: Double = 5 * 60     // 5분 최소 인정
    public static var goalSeconds: Double = 15 * 60       // 15분 정상 목표
    public static var freezesPerWeek = 2                  // product hypothesis, no carry-over
}

public enum LocalDay {
    public static func string(_ date: Date, timeZone: TimeZone) -> String {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = timeZone
        let c = cal.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }
    public static func date(_ s: String) -> Date? {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
        let p = s.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return cal.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
    }
    public static func add(_ s: String, days: Int) -> String {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
        return string(cal.date(byAdding: .day, value: days, to: date(s)!)!, timeZone: TimeZone(identifier: "UTC")!)
    }
    /// ISO week key (Mon-based) for freeze allowance.
    public static func weekKey(_ s: String) -> String {
        var cal = Calendar(identifier: .iso8601); cal.timeZone = TimeZone(identifier: "UTC")!
        let d = date(s)!
        return "\(cal.component(.yearForWeekOfYear, from: d))-W\(cal.component(.weekOfYear, from: d))"
    }
}

public struct StreakState: Codable, Hashable {
    public var logs: [String: DayLog] = [:]
    public var autoFreeze = true
    public init() {}

    /// Adds a session to the day it *started* in local time; dedup by session id so that
    /// zone changes or re-imports never double-credit.
    public mutating func add(_ s: SessionRecord) {
        var log = logs[s.localDate] ?? DayLog(localDate: s.localDate, timeZoneID: s.timeZoneID)
        guard !log.sessions.contains(where: { $0.id == s.id }) else { return }
        log.sessions.append(s)
        log.activeSeconds += s.activeSeconds
        log.wallSeconds += s.wallSeconds
        log.frozen = false
        logs[s.localDate] = log
    }

    public func freezesUsed(inWeekOf day: String) -> Int {
        let wk = LocalDay.weekKey(day)
        return logs.values.filter { $0.frozen && LocalDay.weekKey($0.localDate) == wk }.count
    }

    /// Mark a missed day as protected (manual "휴식" or auto). Returns false if the weekly allowance is used.
    @discardableResult
    public mutating func freeze(_ day: String) -> Bool {
        if logs[day]?.countsAsPractice == true { return false }
        guard freezesUsed(inWeekOf: day) < StreakRules.freezesPerWeek else { return false }
        var log = logs[day] ?? DayLog(localDate: day, timeZoneID: TimeZone.current.identifier)
        log.frozen = true
        logs[day] = log
        return true
    }

    /// Apply auto-freeze to past missed days (yesterday backwards) when enabled.
    public mutating func applyAutoFreeze(today: String, lookback: Int = 7) {
        guard autoFreeze else { return }
        for k in stride(from: lookback, through: 1, by: -1) {
            let d = LocalDay.add(today, days: -k)
            guard let firstDay = logs.keys.min(), d > firstDay else { continue }
            if logs[d]?.countsAsPractice != true && logs[d]?.frozen != true { freeze(d) }
        }
    }

    /// Current streak counting practice days and frozen days; today not yet practiced doesn't break it.
    public func current(today: String) -> (days: Int, practiceDays: Int, frozenDays: Int) {
        var day = today
        if logs[day]?.countsAsPractice != true && logs[day]?.frozen != true { day = LocalDay.add(day, days: -1) }
        var n = 0, p = 0, f = 0
        while let log = logs[day], log.countsAsPractice || log.frozen {
            n += 1; if log.countsAsPractice { p += 1 } else { f += 1 }
            day = LocalDay.add(day, days: -1)
        }
        return (n, p, f)
    }

    public var totalPracticeDays: Int { logs.values.filter(\.countsAsPractice).count }
}

// MARK: - Local reminders (pure policy; UserNotifications lives in the app layer)

public struct ReminderSettings: Codable, Hashable {
    public var enabled = false
    public var hour = 20, minute = 0
    public var quietStartHour = 22, quietEndHour = 8
    public var weeklySummary = false
    public init() {}

    public func isQuiet(hour h: Int) -> Bool {
        quietStartHour > quietEndHour ? (h >= quietStartHour || h < quietEndHour) : (h >= quietStartHour && h < quietEndHour)
    }

    /// One reminder per day at most; cancelled when today's minimum is already met.
    public func shouldSchedule(todayMetMinimum: Bool) -> Bool { enabled && !todayMetMinimum && !isQuiet(hour: hour) }
}
