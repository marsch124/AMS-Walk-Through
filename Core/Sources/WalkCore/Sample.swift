import Foundation

// Invented data for the pictures, the screen tests and the "Start with examples" button. Nothing here is real.

public extension WalkData {
    /// The example steps and lists (no history). Used by "Start with examples" on a first start.
    static func examples(now: Date = .stamp) -> WalkData {
        func s(_ id: String, _ title: String, _ line: String, _ app: String, _ link: String, must: Bool = true, min: Int = 1, tile: String = "",
               symbol: String = "", colour: String = "") -> Step {
            Step(id: "step_" + id, title: title, line: line, app: app, link: link, must: must, minutes: min, tile: tile, symbol: symbol, colour: colour, now: now)
        }
        let steps = [
            s("garmin", "Garmin Connect", "Sync last night\u{2019}s sleep", "garmin", AppCatalog.garminOpen, min: 1, tile: "sleep"),
            s("habits", "Tracking", "Tick today\u{2019}s habits", "tracking", "amstracking://today", min: 2, tile: "habits"),
            s("tasks", "PARAGON", "Pick tomorrow\u{2019}s three tasks", "paragon", "amspara:///list/today", min: 3, tile: "tasks"),
            s("cal", "Calendar", "Look at tomorrow", "calendar", "calshow://", min: 1, tile: "calendar"),
            s("budget", "Budget", "Check the pay month", "steward", "amsfinancialsteward://", must: false, min: 2, tile: "budget", symbol: "chart.pie.fill", colour: "3F7FE0"),
            s("wealth", "Wealth", "Look at the total", "steward", "amsfinancialsteward://", must: false, min: 1, tile: "wealth"),
            s("diary", "Diary in PARAGON", "Three lines about today", "paragon", "amspara://capture", min: 3, symbol: "pencil.line", colour: "B0466A"),
            s("clothes", "Clothes", "Lay out tomorrow\u{2019}s clothes", "", "", must: false, min: 1, symbol: "tshirt.fill", colour: "6B5B95"),
            s("night", "Magic Morning", "Choose the routine \u{00B7} Good night", "morning", "amsmorning://open", min: 1, tile: "sleep", symbol: "moon.stars.fill", colour: "4B3F8F"),
            s("weather", "Weather", "What to wear today", "weather", "weather://", must: false, min: 1, tile: "weather"),
            s("caltoday", "Calendar", "Look at today", "calendar", "calshow://", min: 1, tile: "calendar"),
            s("training", "Triathlon Training", "See today\u{2019}s session", "triathlon", "amsworkoutsync://today", min: 1, tile: "training"),
            s("inbox", "PARAGON inbox", "Empty the inbox", "paragon", "amspara:///list/inbox", must: false, min: 4, symbol: "tray.full.fill"),
            s("subs", "Subscriptions", "Anything renewing this week?", "subscriptions", "amssubscriptions://inbox", must: false, min: 1, tile: "subscriptions"),
            s("seed", "Seedboard", "Sort the waiting seeds", "seedboard", "seedboard://", must: false, min: 3, tile: "seedboard"),
            s("parcels", "PackTrack", "Parcels on the way", "packtrack", "https://marsch124.github.io/AMS-PackTrack/", must: false, min: 1, tile: "packtrack"),
            s("health", "Health Mgt", "Anything due this week?", "health", "amshealth://", must: false, min: 2, tile: "health"),
            s("reading", "Reading", "Note today\u{2019}s pages", "reading", "amsreading://", must: false, min: 1, tile: "reading"),
        ]
        func l(_ id: String, _ name: String, _ part: PartOfDay, _ ids: [String]) -> WalkList {
            WalkList(id: "list_" + id, name: name, part: part, stepIDs: ids.map { "step_" + $0 }, now: now)
        }
        let lists = [
            l("workeve", "Workday evening", .evening, ["habits", "tasks", "cal", "budget", "diary", "night"]),
            l("frieve", "Friday evening", .evening, ["habits", "budget", "wealth", "subs", "tasks", "cal", "night"]),
            l("sunday", "Sunday review", .evening, ["habits", "inbox", "seed", "parcels", "health", "reading", "cal", "night"]),
            l("workmorn", "Workday morning", .morning, ["garmin", "weather", "caltoday", "training", "tasks"]),
            l("weekendmorn", "Weekend morning", .morning, ["garmin", "weather", "caltoday", "reading"]),
        ]
        var week = WeekPlan(modifiedAt: now)
        for d in 1...5 { week.lists["\(d)m"] = "list_workmorn" }
        for d in 1...4 { week.lists["\(d)e"] = "list_workeve" }
        week.lists["5e"] = "list_frieve"; week.lists["6m"] = "list_weekendmorn"; week.lists["7m"] = "list_weekendmorn"; week.lists["7e"] = "list_sunday"
        week.times = ["6m": 8 * 60 + 30, "7m": 8 * 60 + 30, "7e": 19 * 60, "5e": 21 * 60]
        return WalkData(steps: steps, lists: lists, runs: [], week: week,
                        board: BoardPlan(sizes: ["calendar": "wide", "wealth": "large", "sleep": "wide"], modifiedAt: now))
    }

    /// The examples plus five weeks of invented history, and — when `running` — this slot's walk-through under way
    /// with its first step ticked. For pictures and screen tests only.
    static func sample(now: Date = Date(), running: Bool = false, calendar: Calendar = .current) -> WalkData {
        var data = examples(now: Date(timeIntervalSince1970: 1_760_000_000))
        let clock = WeekClock.now(now, calendar: calendar)
        for back in 1...35 {
            guard let day = Day.adding(clock.day, days: -back, calendar: calendar), let date = Day.date(day, calendar: calendar) else { continue }
            let wd = WeekClock.weekday(date, calendar: calendar)
            for part in PartOfDay.allCases {
                guard let list = data.list(data.week.listID(Slot(wd, part))) else { continue }
                if part == .morning, back % 9 == 4 { continue }                      // a missed morning
                var run = Run.start(list: list, in: data, day: day, part: part, now: date.addingTimeInterval(part == .morning ? 7 * 3600 : 20.5 * 3600))
                let ids = run.record.results.map(\.stepID)
                for (i, id) in ids.enumerated() {
                    let t = run.record.startedAt.addingTimeInterval(Double(i + 1) * 60)
                    let why = StepResult.reasons[(back + i) % 3]
                    if part == .evening, back % 11 == 5 { run.skip(id, reason: why, now: t) }               // an evening let go
                    else if (part == .evening && back % 7 == 3 && i % 3 == 1) || (part == .morning && back % 5 == 2 && i == ids.count - 1) { run.skip(id, reason: why, now: t) }
                    else if i == 0 && back % 4 == 0 { run.selfTick(id, now: t) }
                    else { run.tick(id, now: t); if id == "step_diary", back % 3 == 1 { run.setNote(id, ["A long walk by the river", "Dinner with friends", "Quiet day, early night"][back % 3], now: t) } }
                }
                data.runs.append(run.record)
            }
        }
        if running, let list = data.list(data.week.listID(clock.slot)) ?? data.list("list_workeve") {
            var run = Run.start(list: list, in: data, day: clock.day, part: clock.slot.part, now: now.toMillisecond)
            if let first = run.current { run.selfTick(first.stepID, now: now.toMillisecond) }
            data.runs.append(run.record)
        }
        return data
    }
}

public extension TileReading {
    /// Invented figures for every tile, for the pictures and the demo.
    static func sample(_ key: String, now: Date = Date()) -> TileReading {
        switch key {
        case "wealth": return TileReading(figure: "2,41 M kr", line: "\u{2191} 1,2 % this month", graphic: .spark([20, 21, 20.5, 23, 22.6, 24.8, 24.5, 26.7, 28]), updated: now, week: [23, 22.6, 24.8, 24.5, 26.7, 27.1, 28])
        case "budget": return TileReading(figure: "3 450 kr", line: "left \u{00B7} 9 days to payday", graphic: .bar(0.62), updated: now)
        case "calendar": return TileReading(figure: "3 events", line: "first 09:00 Dentist", graphic: .strip([0.18...0.28, 0.45...0.65, 0.8...0.88]), updated: now, week: [3, 1, 4, 2, 0, 1, 2])
        case "tasks": return TileReading(figure: "4 tomorrow", line: "3 picked", graphic: .dots(total: 4, filled: 3), updated: now)
        case "habits": return TileReading(figure: "7 of 7", line: "all done today", graphic: .dots(total: 7, filled: 7), nothingOpen: true, updated: now, week: [5, 6, 7, 4, 6, 7, 7])
        case "sleep": return TileReading(figure: "6 h 20", line: "last night \u{00B7} goal 6 h", graphic: .bar(1), updated: now, week: [5.8, 6.4, 7.1, 6.0, 5.5, 6.9, 6.3])
        case "training": return TileReading(figure: "Swim 45", line: "tomorrow 06:30", graphic: .dots(total: 7, filled: 4), updated: now, week: [60, 0, 45, 90, 30, 0, 75])
        case "weather": return TileReading(figure: "\u{2212}2\u{00B0} / 3\u{00B0}", line: "snow 14\u{2013}17", graphic: .strip([0.5...0.69]), updated: now)
        case "packtrack": return TileReading(figure: "2 parcels", line: "next: Thursday", graphic: .dots(total: 2, filled: 1), updated: now, week: [1, 2, 3, 3, 2, 2, 2])
        case "countdown": return TileReading(figure: "12 days", line: "to the trip home", graphic: .bar(0.7), updated: now)
        case "subscriptions": return TileReading(figure: "129 kr", line: "renews in 3 days", graphic: .bar(0.9), updated: now)
        case "health": return TileReading(figure: "9 days", line: "to the check-up", graphic: .bar(0.55), updated: now)
        case "reading": return TileReading(figure: "62 %", line: "38 pages left", graphic: .bar(0.62), updated: now)
        case "ferment": return TileReading(figure: "2 jars", line: "taste on Thursday", graphic: .dots(total: 2, filled: 2), updated: now)
        case "seedboard": return TileReading(figure: "3 seeds", line: "waiting to be sorted", graphic: .dots(total: 3, filled: 0), updated: now)
        case "complaints": return TileReading(figure: "7 of 21", line: "Longest run 4 days", graphic: .bar(0.33), updated: now)
        case "big12s": return TileReading(figure: "2 of 3", line: "Three good things today", updated: now, week: [3, 2, 3, 1, 3, 3, 2])
        case "steps": return TileReading(figure: "6\u{202F}480", line: "steps today", graphic: .bar(0.65), updated: now, week: [8.2, 11.4, 6.1, 9.8, 7.5, 12.3, 6.5])
        case "move": return TileReading(figure: "310 kcal", line: "of 500 kcal goal", graphic: .bar(0.62), updated: now, week: [520, 610, 380, 505, 450, 700, 310])
        case "heart": return TileReading(figure: "52 bpm", line: "resting \u{00B7} HRV 48 ms", updated: now, week: [54, 53, 55, 52, 53, 51, 52])
        case "daylight": return TileReading(figure: "6 h 04", line: "up 08:44 \u{00B7} down 14:48", graphic: .bar(0.25), updated: now, week: [6.2, 6.15, 6.1, 6.08, 6.06, 6.05, 6.07])
        default: return .empty
        }
    }
    /// The sample with the 0.6 extras (change since yesterday, Needs you, details) — pictures and demo only.
    static func sampleLive(_ key: String, now: Date = Date()) -> TileReading {
        var r = sample(key, now: now)
        switch key {
        case "wealth": r.change = "+18\u{202F}400 kr"; r.trend = .up; r.details = ["Wealth now: 2,41 M kr", "Goal: 3 M kr by 2030 (80 %)", "Ahead at plan end: 3,2 M kr"]
        case "budget": r.needsYou = true; r.line = "left \u{00B7} 2 to decide"; r.details = ["Spent this month: 5 550 kr", "Left: 3 450 kr", "9 days to payday", "2 items to decide"]
        case "ferment": r.needsYou = true; r.line = "Kimchi ready today"; r.details = ["Kimchi day 7 of 7: taste it today", "Sauerkraut day 9 of 14"]
        case "sleep": r.change = "+25 min"; r.trend = .up
        case "steps": r.change = "\u{2212}1\u{202F}020 steps vs yesterday"; r.trend = .down; r.details = ["Steps so far today: 6\u{202F}480", "Yesterday, the whole day: 7\u{202F}500"]
        case "heart": r.change = "\u{2212}1 bpm"; r.trend = .down
        case "daylight": r.change = "+1 min"; r.trend = .up; r.details = ["Sunrise 08:44, sunset 14:48", "1 min more light than yesterday"]
        case "training": r.details = ["Today: Swim 45 min, 06:30", "Tomorrow: Run 35 min", "This week: 210 of 300 min"]
        default: break
        }
        return r
    }
}
