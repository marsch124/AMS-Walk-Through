import Foundation

// The rules: which slot is "now", how a walk-through runs, how the month view reads the days, and which
// reminders are planned. Pure — no screens, no clock of its own (every moment is handed in), so all of it is tested.

// MARK: - Which slot is now

public enum WeekClock {
    /// From 15:00 the evening walk-through is the one on offer.
    public static let eveningFrom = 15 * 60
    /// Until 03:00 the night still belongs to the evening before.
    public static let nightUntil = 3 * 60

    /// Monday = 1 … Sunday = 7.
    public static func weekday(_ date: Date, calendar: Calendar = .current) -> Int { (calendar.component(.weekday, from: date) + 5) % 7 + 1 }

    /// The slot on offer at a moment, and the day it belongs to. 01:30 on Wednesday = Tuesday evening.
    public static func now(_ date: Date, calendar: Calendar = .current) -> (day: String, slot: Slot) {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        let minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        if minutes < nightUntil {
            let before = calendar.date(byAdding: .day, value: -1, to: date) ?? date
            return (Day.text(before, calendar: calendar), Slot(weekday(before, calendar: calendar), .evening))
        }
        let part: PartOfDay = minutes >= eveningFrom ? .evening : .morning
        return (Day.text(date, calendar: calendar), Slot(weekday(date, calendar: calendar), part))
    }

    /// The slot before this one, with its day: Wednesday morning → Tuesday evening.
    public static func previous(day: String, slot: Slot, calendar: Calendar = .current) -> (day: String, slot: Slot) {
        if slot.part == .evening { return (day, Slot(slot.weekday, .morning)) }
        let before = Day.adding(day, days: -1, calendar: calendar) ?? day
        return (before, Slot((slot.weekday + 5) % 7 + 1, .evening))
    }

    /// A walk-through still being walked keeps its place on screen for this long after the clock moved to the next slot.
    public static let grace: TimeInterval = 3600
    /// A paused walk-through stays on offer this long after it was paused (0.2).
    public static let pausedFor: TimeInterval = 12 * 3600

    /// The weekday whose places a day walks: a Swedish public holiday walks Sunday's when the plan says so (0.2).
    public static func plannedWeekday(day: String, week: WeekPlan, calendar: Calendar = .current) -> Int {
        guard let d = Day.date(day, calendar: calendar) else { return 1 }
        if week.holidaysAsSunday, SwedishHolidays.isHoliday(d, calendar: calendar) { return 7 }
        return weekday(d, calendar: calendar)
    }
    /// The list planned for a day and part, or nil (also nil on a day away).
    public static func plannedList(day: String, part: PartOfDay, data: WalkData, calendar: Calendar = .current) -> WalkList? {
        guard data.week.isAway(day) == nil else { return nil }
        let wd = plannedWeekday(day: day, week: data.week, calendar: calendar)
        return data.list(data.week.listID(Slot(wd, part)))
    }

    /// The slot the Today page shows: the clock's slot — or the one before, while its walk-through is unfinished
    /// and was touched within the last hour (so 15:00 or 03:00 passing does not take a walk away mid-step).
    public static func shown(_ date: Date, data: WalkData, calendar: Calendar = .current) -> (day: String, slot: Slot) {
        let n = now(date, calendar: calendar)
        if data.run(day: n.day, part: n.slot.part) != nil { return n }
        let p = previous(day: n.day, slot: n.slot, calendar: calendar)
        if let run = data.run(day: p.day, part: p.slot.part), !run.isFinished {
            let since = date.timeIntervalSince(run.meta.modifiedAt)
            // A paused one gives way once the slot on the clock has a list and its reminder time has come.
            var nextIsDue = false
            if run.paused, plannedList(day: n.day, part: n.slot.part, data: data, calendar: calendar) != nil {
                let c = calendar.dateComponents([.hour, .minute], from: date)
                var mins = (c.hour ?? 0) * 60 + (c.minute ?? 0)
                if mins < nightUntil { mins += 24 * 60 }
                nextIsDue = mins >= data.week.time(Slot(plannedWeekday(day: n.day, week: data.week, calendar: calendar), n.slot.part))
            }
            if since >= 0, since < (run.paused ? pausedFor : grace), !nextIsDue { return p }
        }
        return n
    }

    /// The slot after this one, with its day: Tuesday evening → Wednesday morning.
    public static func next(day: String, slot: Slot, calendar: Calendar = .current) -> (day: String, slot: Slot) {
        if slot.part == .morning { return (day, Slot(slot.weekday, .evening)) }
        let nextDay = Day.adding(day, days: 1, calendar: calendar) ?? day
        return (nextDay, Slot(slot.weekday % 7 + 1, .morning))
    }
}

// MARK: - A walk-through while it runs

/// One walk-through in progress. The record inside is what is stored; every change stamps it.
public struct Run: Equatable {
    public var record: RunRecord
    public init(record: RunRecord) { self.record = record }

    /// A new walk-through of a list. Short = only the must steps.
    public static func start(list: WalkList, in data: WalkData, day: String, part: PartOfDay, short: Bool = false, now: Date = .stamp) -> Run {
        // A step can stand in a list only once: the second copy could never be ticked.
        var seen = Set<String>()
        let steps = data.steps(of: list, on: day).filter { (!short || $0.must) && seen.insert($0.id).inserted }
        let results = steps.map { StepResult(stepID: $0.id, title: $0.title, app: $0.app) }
        return Run(record: RunRecord(day: day, part: part, listID: list.id, listName: list.name, results: results, short: short, now: now))
    }

    /// The step that is up: the first one still open.
    public var current: StepResult? { record.results.first { $0.state == .open } }
    /// The step after the current one that is still open.
    public var next: StepResult? { record.results.filter { $0.state == .open }.dropFirst().first }
    public var isFinished: Bool { !record.results.contains { $0.state == .open } }
    /// About how many minutes are left: the open steps' minutes (0.2). `minutesOf` gets a step id.
    public func minutesLeft(_ minutesOf: (String) -> Int) -> Int {
        record.results.filter { $0.state == .open }.reduce(0) { $0 + max(0, minutesOf($1.stepID)) }
    }
    /// Adds a step for today only, right after the current one (0.2). A step already in it is not added twice.
    public mutating func addForToday(_ step: Step, now: Date = .stamp) {
        guard !record.results.contains(where: { $0.stepID == step.id }) else { return }
        let r = StepResult(stepID: step.id, title: step.title, app: step.app, extra: true)
        let at = record.results.firstIndex { $0.state == .open }.map { $0 + 1 } ?? record.results.count
        record.results.insert(r, at: min(at, record.results.count))
        record.endedAt = nil; record.paused = false
        record.meta.touch(now)
    }
    public mutating func setNote(_ id: String, _ note: String, now: Date = .stamp) {
        guard let i = record.results.firstIndex(where: { $0.stepID == id }), record.results[i].note != note else { return }
        record.results[i].note = note; record.meta.touch(now)
    }
    public mutating func setPaused(_ on: Bool, now: Date = .stamp) {
        guard record.paused != on else { return }
        record.paused = on; record.meta.touch(now)
    }
    public var total: Int { record.results.count }
    /// 1-based place of the current step ("step 2 of 6"); the total when finished.
    public var place: Int { (record.results.firstIndex { $0.state == .open } ?? max(0, total - 1)) + 1 }

    private mutating func set(_ id: String, _ state: StepState, _ now: Date) {
        guard let i = record.results.firstIndex(where: { $0.stepID == id }), record.results[i].state != state else { return }
        record.results[i].state = state
        if state != .skipped { record.results[i].reason = "" }
        record.paused = false
        record.meta.touch(now)
        // The end is set the moment nothing is open, and taken away again when a tick is taken back.
        record.endedAt = isFinished ? (record.endedAt ?? now) : nil
    }
    /// He came back from the app, or pressed Done.
    public mutating func tick(_ id: String, now: Date = .stamp) { set(id, .done, now) }
    /// The tile said nothing was open there.
    public mutating func selfTick(_ id: String, now: Date = .stamp) { set(id, .selfDone, now) }
    public mutating func skip(_ id: String, reason: String = "", now: Date = .stamp) {
        set(id, .skipped, now)
        if let i = record.results.firstIndex(where: { $0.stepID == id }), record.results[i].reason != reason {
            record.results[i].reason = reason; record.meta.touch(now)
        }
    }
    /// "Not done" takes a tick (or a skip) back; the step is up again.
    public mutating func notDone(_ id: String, now: Date = .stamp) { set(id, .open, now) }

    /// Back (0.4): the step before the current one (or the last one, when all are behind) is up again;
    /// its Done or Skip is taken back. Returns its id, or nil on the first step.
    @discardableResult
    public mutating func back(now: Date = .stamp) -> String? {
        let at = record.results.firstIndex { $0.state == .open } ?? record.results.count
        guard at > 0 else { return nil }
        let id = record.results[at - 1].stepID
        notDone(id, now: now)
        return id
    }
    /// "Skip the whole walk-through" (0.4): every step still open is skipped with the one reason; the walk-through ends.
    public mutating func skipRest(reason: String = "", now: Date = .stamp) {
        for r in record.results where r.state == .open { skip(r.stepID, reason: reason, now: now) }
    }

    /// Ticks the current step by itself while its tile says nothing is open, then looks at the next one.
    /// Returns the ids ticked. `nothingOpen` gets a step id.
    @discardableResult
    public mutating func selfTickWhileNothingOpen(_ nothingOpen: (String) -> Bool, now: Date = .stamp) -> [String] {
        var ticked: [String] = []
        var left = record.results.count          // never more rounds than there are steps
        while left > 0, let c = current, nothingOpen(c.stepID) { selfTick(c.stepID, now: now); ticked.append(c.stepID); left -= 1 }
        return ticked
    }
}

/// When coming back counts. The iPhone cannot say what happened in the other app, so the rule is about time only.
public enum ReturnRule {
    /// Coming back sooner than this is not a visit (the other app did not open, or a system question was closed).
    public static let shortest: TimeInterval = 3
    /// Coming back later than this is no longer "coming back from that step".
    public static let longest: TimeInterval = 3 * 3600
    /// `wentAway`: this app really left the screen after the step was opened (a system question over the app does not count).
    public static func ticks(openedAt: Date, returnedAt: Date, wentAway: Bool = true) -> Bool {
        let gap = returnedAt.timeIntervalSince(openedAt)
        return wentAway && gap >= shortest && gap <= longest
    }
}

// MARK: - The month view

/// One mark per morning and evening. No counter anywhere: a missed slot is just one grey mark.
public enum DayMark: String, Equatable {
    /// Nothing was planned, or the day has not come yet.
    case none
    /// Every step ticked.
    case full
    /// Some steps ticked.
    case part
    /// Planned (or started) and nothing ticked.
    case skipped
}

public struct MonthDay: Equatable, Identifiable {
    public var day: String
    public var number: Int
    /// Monday = 1.
    public var weekday: Int
    public var morning: DayMark
    public var evening: DayMark
    public var isToday: Bool
    public var id: String { day }
}

public struct SkippedStep: Equatable, Identifiable {
    public var title: String
    public var app: String
    public var times: Int
    /// The library step it came from (for "Make it optional"); may be gone from the library by now.
    public var stepID: String = ""
    public var id: String { title + "|" + app }
}

public enum History {
    public static func mark(_ run: RunRecord?) -> DayMark {
        guard let run, !run.results.isEmpty else { return .none }
        if run.ticked == run.results.count { return .full }
        return run.ticked > 0 ? .part : .skipped
    }

    /// The days of the month that holds `date`. A past slot that has a list in the week grid but no walk-through
    /// counts as skipped — but only from the day of the very first walk-through on, so the time before the app is blank.
    public static func month(_ data: WalkData, containing date: Date, today: Date, calendar: Calendar = .current) -> [MonthDay] {
        guard let span = calendar.dateInterval(of: .month, for: date), let count = calendar.range(of: .day, in: .month, for: date)?.count else { return [] }
        let now = WeekClock.now(today, calendar: calendar)
        let todayText = Day.text(today, calendar: calendar)
        let firstEver = data.runs.filter { !$0.isRemoved }.map(\.day).min()
        return (0..<count).compactMap { i in
            guard let d = calendar.date(byAdding: .day, value: i, to: span.start) else { return nil }
            let text = Day.text(d, calendar: calendar), wd = WeekClock.weekday(d, calendar: calendar)
            func mark(_ part: PartOfDay) -> DayMark {
                if let run = data.run(day: text, part: part) {
                    // A walk-through still going on today shows what is ticked so far, never "skipped".
                    let m = History.mark(run)
                    if m == .skipped, !run.isFinished, text == now.day, part == now.slot.part { return .none }
                    return m
                }
                guard let first = firstEver, text >= first else { return .none }
                let isPast = text < now.day || (text == now.day && part == .morning && now.slot.part == .evening)
                return isPast && WeekClock.plannedList(day: text, part: part, data: data, calendar: calendar) != nil ? .skipped : .none
            }
            return MonthDay(day: text, number: i + 1, weekday: wd, morning: mark(.morning), evening: mark(.evening), isToday: text == todayText)
        }
    }

    /// Average minutes from start to the end, per week (Monday first), for the last `weeks` weeks, oldest first.
    /// Only finished walk-throughs count; one longer than 3 hours is left out (left open overnight). nil = none that week.
    public static func minutesPerWeek(_ data: WalkData, weeks: Int = 6, today: Date, calendar: Calendar = .current) -> [(monday: String, minutes: Int?)] {
        let todayText = Day.text(today, calendar: calendar)
        let wd = WeekClock.weekday(today, calendar: calendar)
        guard let thisMonday = Day.adding(todayText, days: -(wd - 1), calendar: calendar) else { return [] }
        return (0..<weeks).reversed().compactMap { back in
            guard let mon = Day.adding(thisMonday, days: -7 * back, calendar: calendar), let sun = Day.adding(mon, days: 6, calendar: calendar) else { return nil }
            let spans = data.runs.filter { !$0.isRemoved && $0.day >= mon && $0.day <= sun }
                .compactMap { r -> Double? in guard let e = r.endedAt else { return nil }; let m = e.timeIntervalSince(r.startedAt) / 60; return m >= 0 && m <= 180 ? m : nil }
            return (mon, spans.isEmpty ? nil : Int((spans.reduce(0, +) / Double(spans.count)).rounded()))
        }
    }

    /// Every walk-through as rows for a spreadsheet: day, part, list, step, state, reason, note. Newest day first.
    public static func csv(_ data: WalkData) -> String {
        func q(_ s: String) -> String { s.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" }) ? "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : s }
        var lines = ["Day,Part,List,Step,App,State,Reason,Note"]
        for r in data.runs.filter({ !$0.isRemoved }).sorted(by: { $0.id > $1.id }) {
            for x in r.results {
                let state: String
                switch x.state { case .done: state = "done"; case .selfDone: state = "ticked by itself"; case .skipped: state = "skipped"; case .open: state = "not reached" }
                lines.append([r.day, r.part.lower, r.listName, x.title, AppCatalog.entry(x.app)?.name ?? "", state, x.reason, x.note].map(q).joined(separator: ","))
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// The steps skipped most in the last `days` days, most first. A step left open in a finished day counts too.
    public static func mostSkipped(_ data: WalkData, days: Int = 30, today: Date, calendar: Calendar = .current, limit: Int = 5) -> [SkippedStep] {
        let todayText = Day.text(today, calendar: calendar)
        guard let from = Day.adding(todayText, days: -days, calendar: calendar) else { return [] }
        var count: [String: SkippedStep] = [:]
        for run in data.runs where !run.isRemoved && run.day >= from && run.day <= todayText {
            for r in run.results where r.state == .skipped || (r.state == .open && run.day < todayText) {
                let key = r.title + "|" + r.app
                count[key, default: SkippedStep(title: r.title, app: r.app, times: 0, stepID: r.stepID)].times += 1
            }
        }
        return count.values.sorted { $0.times != $1.times ? $0.times > $1.times : $0.title < $1.title }.prefix(limit).map { $0 }
    }
}

// MARK: - Reminders

public struct PlannedReminder: Equatable, Identifiable {
    /// "walk.2026-12-08-e" — one per day and part, so planning again replaces, never doubles.
    public var id: String
    public var date: Date
    public var title: String
    public var body: String
    public var day: String
    public var slotKey: String
}

public enum Reminders {
    /// The reminders for the coming days: one per slot that has a list and is not quiet, at the slot's time.
    /// A slot whose walk-through has already been started today gets none.
    /// The second, gentle nudge comes this long after the first when the walk-through has not started (0.2).
    public static let nudgeAfter: TimeInterval = 20 * 60

    public static func plan(_ data: WalkData, from now: Date, days: Int = 7, nudge: Bool = false, calendar: Calendar = .current) -> [PlannedReminder] {
        var out: [PlannedReminder] = []
        let start = calendar.startOfDay(for: now)
        for offset in 0..<days {
            guard let dayStart = calendar.date(byAdding: .day, value: offset, to: start) else { continue }
            let text = Day.text(dayStart, calendar: calendar)
            guard data.week.isAway(text) == nil else { continue }
            let wd = WeekClock.plannedWeekday(day: text, week: data.week, calendar: calendar)
            for part in PartOfDay.allCases {
                let slot = Slot(wd, part)
                guard data.week.reminds(slot), let list = data.list(data.week.listID(slot)) else { continue }
                let minutes = data.week.time(slot)
                guard let when = calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: dayStart) else { continue }
                // Started (or done) already: no reminder and no nudge.
                if data.run(day: text, part: part) != nil { continue }
                let steps = data.steps(of: list, on: text, calendar: calendar)
                guard !steps.isEmpty else { continue }
                let mins = steps.reduce(0) { $0 + max(0, $1.minutes) }
                let body = "\(list.name) \u{00B7} \(Words.steps(steps.count)) \u{00B7} about \(mins) min"
                let id = "walk." + RunRecord.id(day: text, part: part)
                if when > now {
                    out.append(PlannedReminder(id: id, date: when, title: "\(part.word) walk-through", body: body, day: text, slotKey: slot.key))
                }
                let later = when.addingTimeInterval(nudgeAfter)
                if nudge, later > now {
                    out.append(PlannedReminder(id: id + ".nudge", date: later, title: "Still time for your \(part.lower) walk-through",
                                               body: body, day: text, slotKey: slot.key))
                }
            }
        }
        return out.sorted { $0.date < $1.date }
    }
}

public enum Words {
    public static func steps(_ n: Int) -> String { n == 1 ? "1 step" : "\(n) steps" }
    /// 1230 → "20:30"
    public static func clock(_ minutes: Int) -> String { String(format: "%02d:%02d", (minutes / 60) % 24, minutes % 60) }
}
