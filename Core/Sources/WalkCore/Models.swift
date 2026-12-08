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

    public init(id: String = newID("step"), title: String = "", line: String = "", app: String = "", link: String = "",
                must: Bool = true, minutes: Int = 1, tile: String = "", symbol: String = "", colour: String = "", now: Date = .stamp) {
        self.id = id; meta = Meta(now: now); self.title = title; self.line = line; self.app = app; self.link = link
        self.must = must; self.minutes = minutes; self.tile = tile; self.symbol = symbol; self.colour = colour
    }
    enum CodingKeys: String, CodingKey { case id, meta, title, line, app, link, must, minutes, tile, symbol, colour }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        meta = try c.get(.meta, Meta(now: Date(timeIntervalSince1970: 0)))
        title = try c.get(.title, ""); line = try c.get(.line, ""); app = try c.get(.app, ""); link = try c.get(.link, "")
        must = try c.get(.must, true); minutes = try c.get(.minutes, 1); tile = try c.get(.tile, "")
        symbol = try c.get(.symbol, ""); colour = try c.get(.colour, "")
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
    public var modifiedAt: Date
    public init(lists: [String: String] = [:], times: [String: Int] = [:], quiet: [String] = [], modifiedAt: Date = Date(timeIntervalSince1970: 0)) {
        self.lists = lists; self.times = times; self.quiet = quiet; self.modifiedAt = modifiedAt
    }
    enum CodingKeys: String, CodingKey { case lists, times, quiet, modifiedAt }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        lists = try c.get(.lists, [:]); times = try c.get(.times, [:]); quiet = try c.get(.quiet, [])
        modifiedAt = try c.get(.modifiedAt, Date(timeIntervalSince1970: 0))
    }
    public static let defaultMorning = 7 * 60
    public static let defaultEvening = 20 * 60 + 30
    public func listID(_ slot: Slot) -> String? { lists[slot.key] }
    public func time(_ slot: Slot) -> Int { times[slot.key] ?? (slot.part == .morning ? WeekPlan.defaultMorning : WeekPlan.defaultEvening) }
    public func reminds(_ slot: Slot) -> Bool { lists[slot.key] != nil && !quiet.contains(slot.key) }
}

/// The tiles on the Board, in his order. The newest whole board wins between devices.
public struct BoardPlan: Codable, Equatable {
    public var tiles: [String]
    public var modifiedAt: Date
    public init(tiles: [String] = TileCatalog.all.map(\.key), modifiedAt: Date = Date(timeIntervalSince1970: 0)) { self.tiles = tiles; self.modifiedAt = modifiedAt }
    enum CodingKeys: String, CodingKey { case tiles, modifiedAt }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        tiles = try c.get(.tiles, TileCatalog.all.map(\.key)); modifiedAt = try c.get(.modifiedAt, Date(timeIntervalSince1970: 0))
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
    public var id: String { stepID }
    public init(stepID: String, title: String, app: String, state: StepState = .open) { self.stepID = stepID; self.title = title; self.app = app; self.state = state }
    enum CodingKeys: String, CodingKey { case stepID, title, app, state }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        stepID = try c.get(.stepID, ""); title = try c.get(.title, ""); app = try c.get(.app, ""); state = try c.get(.state, .open)
    }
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
    public init(day: String, part: PartOfDay, listID: String, listName: String, results: [StepResult], short: Bool = false, now: Date = .stamp) {
        id = RunRecord.id(day: day, part: part); meta = Meta(now: now)
        self.day = day; self.part = part; self.listID = listID; self.listName = listName; self.results = results; self.short = short
        startedAt = now; endedAt = nil
    }
    public static func id(day: String, part: PartOfDay) -> String { "\(day)-\(part.letter)" }
    enum CodingKeys: String, CodingKey { case id, meta, day, part, listID, listName, results, short, startedAt, endedAt }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        meta = try c.get(.meta, Meta(now: Date(timeIntervalSince1970: 0)))
        day = try c.get(.day, ""); part = try c.get(.part, .evening); listID = try c.get(.listID, ""); listName = try c.get(.listName, "")
        results = try c.get(.results, []); short = try c.get(.short, false)
        startedAt = try c.get(.startedAt, meta.createdAt); endedAt = try c.opt(.endedAt)
    }
    public var ticked: Int { results.filter { $0.state.isTicked }.count }
    public var skipped: Int { results.filter { $0.state == .skipped }.count }
    public var isFinished: Bool { endedAt != nil }
}

// MARK: - The whole file

public struct WalkData: Codable, Equatable {
    public static let currentFormat = 1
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
