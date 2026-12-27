import Foundation

// Everything AMS Walk Through stores. One file in iCloud (`walk.json`), merged record by record.
// 🚨 A new stored field anywhere in here: raise `WalkData.currentFormat` by one in the same version.
// 🚨 Nothing real ever lives in this repository: every example, test and picture uses invented values.

/// What every record carries.
public struct Meta: Codable, Equatable {
    public var createdAt: Date
    public var modifiedAt: Date
    /// Removed records stay as a tombstone so the removal reaches the other devices.
    public var deletedAt: Date?
    public init(now: Date = .stamp) { createdAt = now; modifiedAt = now; deletedAt = nil }
    enum CodingKeys: String, CodingKey { case createdAt, modifiedAt, deletedAt }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        createdAt = try c.get(.createdAt, Date(timeIntervalSince1970: 0))
        modifiedAt = try c.get(.modifiedAt, createdAt)
        deletedAt = try c.opt(.deletedAt)
    }
    public mutating func touch(_ now: Date = .stamp) { modifiedAt = now }
}

// MARK: - A step

/// One stop of a walk-through: an app, the page to open in it, and one line saying what to do there.
/// Steps live in ONE shared library; a list only points at them, so a change shows in every list.
public struct Step: Record {
    public static let kindName = "Step"
    public var id: String
    public var meta: Meta
    /// What the card says big: "PARAGON", "Diary in PARAGON".
    public var title: String
    /// One line: "Pick tomorrow's three tasks".
    public var line: String
    /// The key of the app in `AppCatalog` ("paragon"); "" = an app of his own choosing or no app at all.
    public var app: String
    /// The address that is opened ("amspara:///list/today"); "" = nothing to open, a step you just tick.
    public var link: String
    /// A must step stays in the Short version; an optional one is left out there.
    public var must: Bool
    /// About how long it takes, in minutes (for "about 8 min").
    public var minutes: Int
    /// The key of the tile shown on the card (`TileCatalog`); "" = none.
    public var tile: String
    /// SF Symbol and colour (hex without #) for a step without a catalog app; "" = taken from the catalog.
    public var symbol: String
    public var colour: String
    /// How often the step is in its walk-throughs (0.2): every time, even or odd weeks, or the first of its weekday in a month.
    public var repeats: StepRepeat

    public init(id: String = newID("step"), title: String = "", line: String = "", app: String = "", link: String = "",
                must: Bool = true, minutes: Int = 1, tile: String = "", symbol: String = "", colour: String = "",
                repeats: StepRepeat = .always, now: Date = .stamp) {
        self.id = id; meta = Meta(now: now); self.title = title; self.line = line; self.app = app; self.link = link
        self.must = must; self.minutes = minutes; self.tile = tile; self.symbol = symbol; self.colour = colour; self.repeats = repeats
    }
    enum CodingKeys: String, CodingKey { case id, meta, title, line, app, link, must, minutes, tile, symbol, colour, repeats }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        meta = try c.get(.meta, Meta(now: Date(timeIntervalSince1970: 0)))
        title = try c.get(.title, ""); line = try c.get(.line, ""); app = try c.get(.app, ""); link = try c.get(.link, "")
        must = try c.get(.must, true); minutes = try c.get(.minutes, 1); tile = try c.get(.tile, "")
        symbol = try c.get(.symbol, ""); colour = try c.get(.colour, ""); repeats = try c.get(.repeats, .always)
        // 0.6.4: a step of an app that was replaced opens the new app — the same on every device, whatever saved it.
        if let new = AppCatalog.replaced[app] {
            if app == "packtrack", title == "PackTrack" { title = "Order Journey" }
            app = new
        }
        link = AppCatalog.currentLink(link)
    }
}

/// How often a step comes up. Weeks are counted the ISO way (week 1 holds the year's first Thursday).
public enum StepRepeat: String, Codable, CaseIterable, Identifiable {
    case always, evenWeeks, oddWeeks, monthFirst
    public var id: String { rawValue }
    public init(from decoder: Decoder) throws {
        self = StepRepeat(rawValue: (try? decoder.singleValueContainer().decode(String.self)) ?? "") ?? .always
    }
    public var words: String {
        switch self {
        case .always: return "Every time"
        case .evenWeeks: return "Every other week (A)"
        case .oddWeeks: return "Every other week (B)"
        case .monthFirst: return "First in the month"
        }
    }
    /// Short words for a row: "" for every time.
    public var short: String {
        switch self {
        case .always: return ""
        case .evenWeeks, .oddWeeks: return "every other week"
        case .monthFirst: return "1st in month"
        }
    }
    /// Weeks since Monday 1 Jan 2001.
    public static func weekCount(_ d: Date, calendar: Calendar = .current) -> Int {
        let start = calendar.date(from: DateComponents(year: 2001, month: 1, day: 1)) ?? Date(timeIntervalSince1970: 978_307_200)
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: d)).day ?? 0
        return Int((Double(days) / 7).rounded(.down))
    }
    /// The "every other week" that includes the week of `d`.
    public static func everyOther(startingWeekOf d: Date, calendar: Calendar = .current) -> StepRepeat {
        weekCount(d, calendar: calendar) % 2 == 0 ? .evenWeeks : .oddWeeks
    }
    /// Is the step in a walk-through on this day ("2026-12-08")?
    public func isDue(day: String, calendar: Calendar = .current) -> Bool {
        guard self != .always, let d = Day.date(day, calendar: calendar) else { return true }
        switch self {
        case .always: return true
        case .evenWeeks, .oddWeeks:
            // Weeks counted on from Monday 1 Jan 2001, so "every other week" never comes twice in a row at New Year
            // (an ISO year with week 53 would). Week A = an even count.
            return (StepRepeat.weekCount(d, calendar: calendar) % 2 == 0) == (self == .evenWeeks)
        case .monthFirst: return calendar.component(.day, from: d) <= 7
        }
    }
}

// MARK: - A list (a named walk-through)

public enum PartOfDay: String, Codable, CaseIterable, Identifiable {
    case morning, evening
    public var id: String { rawValue }
    public init(from decoder: Decoder) throws {
        self = PartOfDay(rawValue: (try? decoder.singleValueContainer().decode(String.self)) ?? "") ?? .evening
    }
    public var word: String { self == .morning ? "Morning" : "Evening" }
    public var lower: String { self == .morning ? "morning" : "evening" }
    /// The letter in a slot key ("2e").
    public var letter: String { self == .morning ? "m" : "e" }
    public var symbol: String { self == .morning ? "sunrise.fill" : "moon.stars.fill" }
}

/// A named walk-through ("Workday evening"): steps from the library, in order.
public struct WalkList: Record {
    public static let kindName = "List"
    public var id: String
    public var meta: Meta
    public var name: String
    /// What it is meant for; only sorts the lists when you pick one for a slot. Any list fits any slot.
    public var part: PartOfDay
    public var stepIDs: [String]
    public init(id: String = newID("list"), name: String = "", part: PartOfDay = .evening, stepIDs: [String] = [], now: Date = .stamp) {
        self.id = id; meta = Meta(now: now); self.name = name; self.part = part; self.stepIDs = stepIDs
    }
    enum CodingKeys: String, CodingKey { case id, meta, name, part, stepIDs }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        meta = try c.get(.meta, Meta(now: Date(timeIntervalSince1970: 0)))
        name = try c.get(.name, ""); part = try c.get(.part, .evening); stepIDs = try c.get(.stepIDs, [])
    }
}

// MARK: - The week grid

/// One of the 14 places in the week: a weekday (1 = Monday … 7 = Sunday) and morning or evening.
public struct Slot: Hashable, Identifiable {
    public var weekday: Int
    public var part: PartOfDay
    public init(_ weekday: Int, _ part: PartOfDay) { self.weekday = weekday; self.part = part }
    public var id: String { key }
    public var key: String { "\(weekday)\(part.letter)" }
    public init?(key: String) {
        guard key.count == 2, let w = Int(key.prefix(1)), (1...7).contains(w) else { return nil }
        switch key.suffix(1) { case "m": self.init(w, .morning); case "e": self.init(w, .evening); default: return nil }
    }
    public static let all: [Slot] = (1...7).flatMap { [Slot($0, .morning), Slot($0, .evening)] }
    public static let dayNames = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
    public static let dayShort = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    public var dayName: String { Slot.dayNames[weekday - 1] }
    /// "Tuesday evening"
    public var name: String { "\(dayName) \(part.lower)" }
}

/// Which list each slot runs, and when it reminds. Changed as ONE thing: the newest whole plan wins between devices.
public struct WeekPlan: Codable, Equatable {
    /// Slot key ("2e") → list id. A slot without an entry has no walk-through.
    public var lists: [String: String]
    /// Slot key → minutes after midnight for the reminder (20:30 = 1230).
    public var times: [String: Int]
    /// Slot keys whose reminder is switched off.
    public var quiet: [String]
    /// Away: no walk-throughs and no reminders on these days, and History leaves them blank (0.2).
    public var away: [AwaySpan]
    /// Swedish public holidays walk Sunday's lists (0.2; on unless switched off).
    public var holidaysAsSunday: Bool
    public var modifiedAt: Date
    public init(lists: [String: String] = [:], times: [String: Int] = [:], quiet: [String] = [], away: [AwaySpan] = [],
                holidaysAsSunday: Bool = true, modifiedAt: Date = Date(timeIntervalSince1970: 0)) {
        self.lists = lists; self.times = times; self.quiet = quiet; self.away = away; self.holidaysAsSunday = holidaysAsSunday; self.modifiedAt = modifiedAt
    }
    enum CodingKeys: String, CodingKey { case lists, times, quiet, away, holidaysAsSunday, modifiedAt }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        lists = try c.get(.lists, [:]); times = try c.get(.times, [:]); quiet = try c.get(.quiet, [])
        away = try c.get(.away, []); holidaysAsSunday = try c.get(.holidaysAsSunday, true)
        modifiedAt = try c.get(.modifiedAt, Date(timeIntervalSince1970: 0))
    }
    public static let defaultMorning = 7 * 60
    public static let defaultEvening = 20 * 60 + 30
    public func listID(_ slot: Slot) -> String? { lists[slot.key] }
    public func time(_ slot: Slot) -> Int { times[slot.key] ?? (slot.part == .morning ? WeekPlan.defaultMorning : WeekPlan.defaultEvening) }
    public func reminds(_ slot: Slot) -> Bool { lists[slot.key] != nil && !quiet.contains(slot.key) }
    /// Is this day ("2026-12-24") inside an away span?
    public func isAway(_ day: String) -> AwaySpan? { away.first { $0.contains(day) } }
    /// The weekdays (1 = Monday … 7 = Sunday) on which a list runs in this part of the day (0.4: the day letters).
    public func days(of listID: String, part: PartOfDay) -> [Int] {
        (1...7).filter { lists[Slot($0, part).key] == listID }
    }
    /// The time a list usually reminds at: its first day's time, or the part's default.
    public func usualTime(of listID: String, part: PartOfDay) -> Int {
        if let d = days(of: listID, part: part).first { return time(Slot(d, part)) }
        return part == .morning ? WeekPlan.defaultMorning : WeekPlan.defaultEvening
    }
    /// A tap on a day letter (0.4): puts the list on that day (replacing what was there, with the list's usual time)
    /// or takes it off (only when that day really runs this list). Returns the list that was replaced, if any.
    @discardableResult
    public mutating func setDay(_ weekday: Int, list listID: String, part: PartOfDay, on: Bool) -> String? {
        guard (1...7).contains(weekday) else { return nil }
        let key = Slot(weekday, part).key
        if on {
            let before = lists[key]
            guard before != listID else { return nil }
            let t = usualTime(of: listID, part: part)
            let wasQuiet = days(of: listID, part: part).first.map { quiet.contains(Slot($0, part).key) } ?? false
            lists[key] = listID; times[key] = t
            quiet.removeAll { $0 == key }; if wasQuiet { quiet.append(key) }
            return before
        } else {
            guard lists[key] == listID else { return nil }
            lists[key] = nil; times[key] = nil; quiet.removeAll { $0 == key }
            return nil
        }
    }
    /// Copies one day's two places (list, time, quiet) to other days.
    public mutating func copy(day from: Int, to days: [Int]) {
        for d in days where d != from {
            for part in PartOfDay.allCases {
                let a = Slot(from, part).key, b = Slot(d, part).key
                lists[b] = lists[a]; times[b] = times[a]
                quiet.removeAll { $0 == b }; if quiet.contains(a) { quiet.append(b) }
            }
        }
    }
}

/// Days away, both ends included ("2026-12-20" to "2027-01-06").
public struct AwaySpan: Codable, Equatable, Hashable, Identifiable {
    public var from: String
    public var to: String
    public var id: String { from + "_" + to }
    public init(from: String, to: String) { self.from = min(from, to); self.to = max(from, to) }
    public func contains(_ day: String) -> Bool { day >= from && day <= to }
}

/// The tiles on the Board, in his order. The newest whole board wins between devices.
public struct BoardPlan: Codable, Equatable {
    /// The morning Board (and the only one before 0.2).
    public var tiles: [String]
    /// The evening Board (0.2); nil = the same tiles as the morning one.
    public var evening: [String]?
    /// Tile key → "small", "wide" or "large" (0.2); missing = small.
    public var sizes: [String: String]
    /// 0.6: tiles already put on his Boards once by an update — never put back after he hid them (synced with the Board).
    public var offered: [String]
    public var modifiedAt: Date
    public init(tiles: [String] = TileCatalog.all.map(\.key), evening: [String]? = nil, sizes: [String: String] = [:], offered: [String] = [], modifiedAt: Date = Date(timeIntervalSince1970: 0)) {
        self.tiles = tiles; self.evening = evening; self.sizes = sizes; self.offered = offered; self.modifiedAt = modifiedAt
    }
    enum CodingKeys: String, CodingKey { case tiles, evening, sizes, offered, modifiedAt }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        tiles = try c.get(.tiles, TileCatalog.all.map(\.key)); evening = try c.opt(.evening); sizes = try c.get(.sizes, [:])
        offered = try c.get(.offered, [])
        modifiedAt = try c.get(.modifiedAt, Date(timeIntervalSince1970: 0))
    }
    public func tiles(_ part: PartOfDay) -> [String] { part == .evening ? (evening ?? tiles) : tiles }
    public mutating func set(_ part: PartOfDay, _ keys: [String]) { if part == .evening { evening = keys } else { tiles = keys } }
    public func size(_ key: String) -> TileSize { TileSize(rawValue: sizes[key] ?? "") ?? .small }
}

/// How much room a tile takes on the Board: a third, two thirds, or the whole row (taller).
public enum TileSize: String, CaseIterable, Identifiable {
    case small, wide, large
    public var id: String { rawValue }
    public var columns: Int { self == .small ? 1 : self == .wide ? 2 : 3 }
    public var words: String { self == .small ? "Small" : self == .wide ? "Wide" : "Large" }
    /// Rows of tiles in his order: each row holds `perRow` columns; a tile that does not fit starts the next row.
    public static func rows(_ keys: [String], size: (String) -> TileSize, perRow: Int = 3) -> [[String]] {
        var out: [[String]] = [], row: [String] = [], used = 0
        for k in keys {
            let n = min(perRow, size(k).columns * max(1, perRow / 3))
            if used + n > perRow, !row.isEmpty { out.append(row); row = []; used = 0 }
            row.append(k); used += n
        }
        if !row.isEmpty { out.append(row) }
        return out
    }
}

// MARK: - What happened (history)

public enum StepState: String, Codable {
    /// Not reached yet, or taken back with "Not done".
    case open
    /// Ticked: he came back from the app, or pressed Done.
    case done
    /// Ticked by itself: the app's tile said nothing was open there.
    case selfDone
    case skipped
    public init(from decoder: Decoder) throws {
        self = StepState(rawValue: (try? decoder.singleValueContainer().decode(String.self)) ?? "") ?? .open
    }
    public var isTicked: Bool { self == .done || self == .selfDone }
}

public struct StepResult: Codable, Equatable, Identifiable {
    public var stepID: String
    /// The step's title and app as they were that day (the library may change later).
    public var title: String
    public var app: String
    public var state: StepState
    /// A short note after Done ("what I did"), shown in History (0.2).
    public var note: String
    /// Why it was skipped: one of `reasons` (or an older word such as "no time"), or "" (0.2).
    public var reason: String
    /// Added for this day only, not in the list (0.2).
    public var extra: Bool
    public var id: String { stepID }
    public init(stepID: String, title: String, app: String, state: StepState = .open, note: String = "", reason: String = "", extra: Bool = false) {
        self.stepID = stepID; self.title = title; self.app = app; self.state = state; self.note = note; self.reason = reason; self.extra = extra
    }
    enum CodingKeys: String, CodingKey { case stepID, title, app, state, note, reason, extra }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        stepID = try c.get(.stepID, ""); title = try c.get(.title, ""); app = try c.get(.app, ""); state = try c.get(.state, .open)
        note = try c.get(.note, ""); reason = try c.get(.reason, ""); extra = try c.get(.extra, false)
        // 0.6.4: a step still open in today's walk-through follows its new app; what is done or skipped stays as it was.
        if state == .open, app == "packtrack" { if title == "PackTrack" { title = "Order Journey" }; app = "orderjourney" }
    }
    /// The answers to "Why skip?" (0.4: a clear question with four answers; older walk-throughs keep their words).
    public static let reasons = ["busy", "not needed today", "later", "other"]
}

/// One walk-through of one slot on one day. id = "2026-12-08-e": one per day and part, so two devices meet in it.
public struct RunRecord: Record {
    public static let kindName = "Walk-through"
    public var id: String
    public var meta: Meta
    /// "2026-12-08" — the day the slot belongs to (an evening walked after midnight still belongs to the day before).
    public var day: String
    public var part: PartOfDay
    public var listID: String
    public var listName: String
    public var results: [StepResult]
    /// The Short version: optional steps were left out.
    public var short: Bool
    public var startedAt: Date
    public var endedAt: Date?
    /// Pressed "Pause": the walk-through stays on offer to carry on later, also after its time (0.2).
    public var paused: Bool
    public init(day: String, part: PartOfDay, listID: String, listName: String, results: [StepResult], short: Bool = false, now: Date = .stamp) {
        id = RunRecord.id(day: day, part: part); meta = Meta(now: now)
        self.day = day; self.part = part; self.listID = listID; self.listName = listName; self.results = results; self.short = short
        startedAt = now; endedAt = nil; paused = false
    }
    public static func id(day: String, part: PartOfDay) -> String { "\(day)-\(part.letter)" }
    enum CodingKeys: String, CodingKey { case id, meta, day, part, listID, listName, results, short, startedAt, endedAt, paused }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        meta = try c.get(.meta, Meta(now: Date(timeIntervalSince1970: 0)))
        day = try c.get(.day, ""); part = try c.get(.part, .evening); listID = try c.get(.listID, ""); listName = try c.get(.listName, "")
        results = try c.get(.results, []); short = try c.get(.short, false)
        startedAt = try c.get(.startedAt, meta.createdAt); endedAt = try c.opt(.endedAt); paused = try c.get(.paused, false)
    }
    public var ticked: Int { results.filter { $0.state.isTicked }.count }
    public var skipped: Int { results.filter { $0.state == .skipped }.count }
    public var isFinished: Bool { endedAt != nil }
}

// MARK: - The whole file

public struct WalkData: Codable, Equatable {
    public static let currentFormat = 2
    public var format: Int
    public var steps: [Step]
    public var lists: [WalkList]
    public var runs: [RunRecord]
    public var week: WeekPlan
    public var board: BoardPlan
    /// Records this version could not read, kept exactly as they were in the file and written back untouched.
    public var unreadableSteps: [JSONValue]
    public var unreadableLists: [JSONValue]
    public var unreadableRuns: [JSONValue]

    public init(steps: [Step] = [], lists: [WalkList] = [], runs: [RunRecord] = [], week: WeekPlan = WeekPlan(), board: BoardPlan = BoardPlan()) {
        format = WalkData.currentFormat
        self.steps = steps; self.lists = lists; self.runs = runs; self.week = week; self.board = board
        unreadableSteps = []; unreadableLists = []; unreadableRuns = []
    }
    enum CodingKeys: String, CodingKey { case format, steps, lists, runs, week, board }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        format = try c.get(.format, 1)
        let s: (items: [Step], unreadable: [JSONValue]) = try c.lossy(.steps)
        let l: (items: [WalkList], unreadable: [JSONValue]) = try c.lossy(.lists)
        let r: (items: [RunRecord], unreadable: [JSONValue]) = try c.lossy(.runs)
        steps = s.items; unreadableSteps = s.unreadable
        lists = l.items; unreadableLists = l.unreadable
        runs = r.items; unreadableRuns = r.unreadable
        week = try c.get(.week, WeekPlan()); board = try c.get(.board, BoardPlan())
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(max(format, WalkData.currentFormat), forKey: .format)
        var s = c.nestedUnkeyedContainer(forKey: .steps)
        for x in steps { try s.encode(x) }; for x in unreadableSteps { try s.encode(x) }
        var l = c.nestedUnkeyedContainer(forKey: .lists)
        for x in lists { try l.encode(x) }; for x in unreadableLists { try l.encode(x) }
        var r = c.nestedUnkeyedContainer(forKey: .runs)
        for x in runs { try r.encode(x) }; for x in unreadableRuns { try r.encode(x) }
        try c.encode(week, forKey: .week); try c.encode(board, forKey: .board)
    }

    /// A file written by a newer version of the app: this version shows it but never writes over it.
    public var isFromNewerVersion: Bool { format > WalkData.currentFormat }

    // What the screens read: removed records left out.
    public var liveSteps: [Step] { steps.filter { !$0.isRemoved } }
    public var liveLists: [WalkList] { lists.filter { !$0.isRemoved } }
    public func step(_ id: String) -> Step? { steps.first { $0.id == id && !$0.isRemoved } }
    public func list(_ id: String?) -> WalkList? { guard let id else { return nil }; return lists.first { $0.id == id && !$0.isRemoved } }
    /// The steps of a list, in order; a step removed from the library is left out.
    public func steps(of list: WalkList) -> [Step] { list.stepIDs.compactMap { step($0) } }
    /// The steps of a list that are due on that day (a step for even weeks is left out in an odd week).
    public func steps(of list: WalkList, on day: String, calendar: Calendar = .current) -> [Step] {
        steps(of: list).filter { $0.repeats.isDue(day: day, calendar: calendar) }
    }
    public func run(day: String, part: PartOfDay) -> RunRecord? { runs.first { $0.id == RunRecord.id(day: day, part: part) && !$0.isRemoved } }
    /// In how many lists a step is used (shown before it is removed from the library).
    public func listsUsing(_ stepID: String) -> [WalkList] { liveLists.filter { $0.stepIDs.contains(stepID) } }
    /// About how long a list takes: "about 8 min".
    public func minutes(of list: WalkList, short: Bool = false) -> Int { steps(of: list).filter { !short || $0.must }.reduce(0) { $0 + max(0, $1.minutes) } }

    /// Two copies of the file become one: newest change per record wins; the newest whole week plan and board win.
    public static func merged(_ a: WalkData, _ b: WalkData) -> WalkData {
        var out = a
        out.format = max(a.format, b.format)
        out.steps = mergeRecords(a.steps, b.steps)
        out.lists = mergeRecords(a.lists, b.lists)
        out.runs = mergeRecords(a.runs, b.runs)
        if b.week.modifiedAt > a.week.modifiedAt { out.week = b.week }
        if b.board.modifiedAt > a.board.modifiedAt { out.board = b.board }
        out.unreadableSteps = keepOnce(a.unreadableSteps + b.unreadableSteps)
        out.unreadableLists = keepOnce(a.unreadableLists + b.unreadableLists)
        out.unreadableRuns = keepOnce(a.unreadableRuns + b.unreadableRuns)
        return out
    }
    private static func keepOnce(_ list: [JSONValue]) -> [JSONValue] {
        var out: [JSONValue] = []
        for v in list where !out.contains(v) { out.append(v) }
        return out
    }
}
