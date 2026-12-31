import Foundation

// The apps a step can open and the tiles a step or the Board can show. One table each, so every app has ONE
// colour and ONE symbol in the whole app (sign rule: a colour means one thing).
// Symbols are Apple's SF Symbols (the rule for apps started after 29 Nov 2026). No teal anywhere.

public struct AppLink: Equatable, Identifiable {
    public var name: String
    public var url: String
    public var id: String { url }
    public init(_ name: String, _ url: String) { self.name = name; self.url = url }
}

public struct AppEntry: Equatable, Identifiable {
    public var key: String
    public var name: String
    public var symbol: String
    /// Hex without #, the app's colour by day; the night colour is made from it on screen.
    public var hex: String
    /// The pages that can be opened; the first is the usual one.
    public var links: [AppLink]
    /// The tile that belongs to this app by default ("" = none).
    public var tile: String
    public var id: String { key }
}

public enum AppCatalog {
    public static let all: [AppEntry] = [
        AppEntry(key: "paragon", name: "PARAGON", symbol: "list.bullet.rectangle.fill", hex: "E8604C",
                 links: [AppLink("Today list", "amspara:///list/today"), AppLink("Inbox", "amspara:///list/inbox"), AppLink("Capture a thought", "amspara://capture")], tile: "tasks"),
        AppEntry(key: "tracking", name: "Tracking", symbol: "checkmark.circle.fill", hex: "7A5AF8",
                 links: [AppLink("Today", "amstracking://today"), AppLink("Yesterday", "amstracking://yesterday")], tile: "habits"),
        AppEntry(key: "morning", name: "Magic Morning", symbol: "sunrise.fill", hex: "E58A2E",
                 links: [AppLink("Open", "amsmorning://open")], tile: "sleep"),
        AppEntry(key: "steward", name: "Financial Steward", symbol: "banknote.fill", hex: "2E9E5B",
                 links: [AppLink("Open", "amsfinancialsteward://"), AppLink("To decide", "amsfinancialsteward://open/to-decide"), AppLink("Cash", "amsfinancialsteward://cash")], tile: "budget"),
        AppEntry(key: "calendar", name: "Calendar", symbol: "calendar", hex: "E0453A",
                 links: [AppLink("Apple Calendar", "calshow://")], tile: "calendar"),
        AppEntry(key: "triathlon", name: "Triathlon Training", symbol: "figure.run", hex: "F0792A",
                 links: [AppLink("Today", "amsworkoutsync://today"), AppLink("Plan", "amsworkoutsync://plan"), AppLink("Body", "amsworkoutsync://body")], tile: "training"),
        AppEntry(key: "weather", name: "Weather", symbol: "cloud.sun.fill", hex: "4A9BE8",
                 links: [AppLink("Apple Weather", "weather://")], tile: "weather"),
        AppEntry(key: "health", name: "Health Mgt", symbol: "heart.text.square.fill", hex: "D9506E",
                 links: [AppLink("Open", "amshealth://")], tile: "health"),
        AppEntry(key: "subscriptions", name: "Subscriptions", symbol: "arrow.triangle.2.circlepath", hex: "8E4FD0",
                 links: [AppLink("Inbox", "amssubscriptions://inbox")], tile: "subscriptions"),
        AppEntry(key: "reading", name: "Reading", symbol: "book.fill", hex: "7A8F2A",
                 links: [AppLink("Open", "amsreading://")], tile: "reading"),
        AppEntry(key: "ferment", name: "Ferment Log", symbol: "waterbottle.fill", hex: "C9A227",
                 links: [AppLink("Open", "amsfermentlog://")], tile: "ferment"),
        AppEntry(key: "seedboard", name: "Seedboard", symbol: "leaf.fill", hex: "5FA83A",
                 links: [AppLink("Open", "seedboard://")], tile: "seedboard"),
        AppEntry(key: "countdown", name: "CountDown", symbol: "hourglass", hex: "C2378A",
                 links: [AppLink("Open", AppCatalog.countdownOpen)], tile: "countdown"),
        AppEntry(key: "big12s", name: "Big 12S", symbol: "book.closed.fill", hex: "3B3FA8",
                 links: [AppLink("Today", "big12s://today")], tile: "big12s"),
        AppEntry(key: "workout", name: "Workout Companion", symbol: "dumbbell.fill", hex: "B5451B",
                 links: [AppLink("Open", "amsworkouts://")], tile: ""),
        AppEntry(key: "shopping", name: "Shopping Companion", symbol: "cart.fill", hex: "D4691E",
                 links: [AppLink("Open", "amsshopping://")], tile: ""),
        AppEntry(key: "packing", name: "Packing", symbol: "suitcase.fill", hex: "5466C9",
                 links: [AppLink("Open", "amspacking://")], tile: ""),
        AppEntry(key: "watchlater", name: "WatchLater", symbol: "play.rectangle.fill", hex: "C0392B",
                 links: [AppLink("Open", "amswatchlater://")], tile: ""),
        // 0.6.4: Apnea lives in Breath & Cold since 26 Dec 2026, beside Cold Shower and Breathing.
        AppEntry(key: "breathcold", name: "Breath & Cold", symbol: "lungs.fill", hex: "2F6FB7",
                 links: [AppLink("Cold Shower", "amsbreathcold://cold"), AppLink("Breathing", "amsbreathcold://breathe"),
                         AppLink("Apnea", "amsbreathcold://apnea")], tile: ""),
        AppEntry(key: "divelog", name: "Dive Log", symbol: "water.waves", hex: "1F4E9E",
                 links: [AppLink("Open", "amsdivelog://")], tile: ""),
        AppEntry(key: "fantastical", name: "Fantastical", symbol: "calendar.badge.clock", hex: "B8323C",
                 links: [AppLink("Today", AppCatalog.fantasticalToday), AppLink("Tomorrow", AppCatalog.fantasticalTomorrow)], tile: "calendar"),
        AppEntry(key: "garmin", name: "Garmin Connect", symbol: "applewatch.radiowaves.left.and.right", hex: "1E3A5F",
                 links: [AppLink("Open", AppCatalog.garminOpen)], tile: "sleep"),
        AppEntry(key: "instructions", name: "Instructions", symbol: "number.square.fill", hex: "E6007A",
                 links: [AppLink("Open", AppCatalog.instructionsOpen)], tile: ""),
        AppEntry(key: "stopcomplaining", name: "Stop Complaining", symbol: "circle.circle.fill", hex: "AF52DE",
                 links: [AppLink("Open", AppCatalog.stopOpen), AppLink("Evening check", "amsstop://evening"),
                         AppLink("I complained", "amsstop://complained"), AppLink("Today", "amsstop://today")], tile: "complaints"),
        AppEntry(key: "applehealth", name: "Apple Health", symbol: "heart.fill", hex: "E0356B",
                 links: [AppLink("Open", "x-apple-health://")], tile: "steps"),
        // 0.6 (his note of 21 Dec 2026): three more of his apps a step can open.
        AppEntry(key: "orderjourney", name: "Order Journey", symbol: "box.truck.fill", hex: "CC5A71",
                 links: [AppLink("Open", "amsorderjourney://")], tile: "packtrack"),
        AppEntry(key: "inventory", name: "Inventory", symbol: "archivebox.fill", hex: "8C6D1F",
                 links: [AppLink("Open", "amsinventory://")], tile: ""),
        AppEntry(key: "backup", name: "Backup Manager", symbol: "externaldrive.fill", hex: "5D6B7A",
                 links: [AppLink("Today", "amsbackup://today"), AppLink("Backup session", "amsbackup://session")], tile: ""),
        // 0.6.1: Alongside (the OA sponsor companion) opens since its 1.0.1 (amsalongside://).
        AppEntry(key: "alongside", name: "Alongside", symbol: "person.2.fill", hex: "E3A33B",
                 links: [AppLink("Open", "amsalongside://")], tile: ""),
        // 0.6.5: his new apps of 31 Dec 2026. All answer their link since that evening; an older version on the
        // device leads to its TestFlight page (`testFlight`). Usage Meter is a Mac app: not here.
        AppEntry(key: "tryit", name: "Try It", symbol: "flask.fill", hex: "34407F",
                 links: [AppLink("Open", "amstryit://")], tile: ""),
        AppEntry(key: "formcheck", name: "Form Check", symbol: "figure.golf", hex: "A0522D",
                 links: [AppLink("Open", "amsformcheck://")], tile: ""),
        AppEntry(key: "places", name: "Places We Like", symbol: "mappin.and.ellipse", hex: "D08A00",
                 links: [AppLink("Open", "amsplaces://")], tile: ""),
        AppEntry(key: "paperin", name: "Paper In", symbol: "envelope.open.fill", hex: "9A5B9E",
                 links: [AppLink("Open", "amspaperin://")], tile: ""),
        AppEntry(key: "podcastnotes", name: "Podcast Notes", symbol: "headphones", hex: "5B8EDA",
                 links: [AppLink("Open", "amspodcastnotes://")], tile: ""),
        AppEntry(key: "homewatch", name: "Home Watch", symbol: "house.fill", hex: "295DC8",
                 links: [AppLink("Open", "amshomewatch://")], tile: ""),
        // 0.6.6: four more of his apps; they answer since Garage 0.4.1, Golf 0.7.1, Just in Case 0.2.2 and Reuse 0.4.1.
        AppEntry(key: "garage", name: "Garage", symbol: "car.2.fill", hex: "4A6A8C",
                 links: [AppLink("Open", "amsgarage://")], tile: ""),
        AppEntry(key: "golf", name: "Golf Companion", symbol: "flag.fill", hex: "3E8E41",
                 links: [AppLink("Open", "amsgolf://")], tile: ""),
        AppEntry(key: "justincase", name: "Just in Case", symbol: "lifepreserver.fill", hex: "7B3F6E",
                 links: [AppLink("Open", "amsjustincase://")], tile: ""),
        AppEntry(key: "reuse", name: "Reuse Companion", symbol: "arrow.3.trianglepath", hex: "8861E3",
                 links: [AppLink("Open", "amsreuse://")], tile: ""),
    ]
    public static func entry(_ key: String) -> AppEntry? { let k = replaced[key] ?? key; return all.first { $0.key == k } }

    /// 0.6.4: apps that were replaced by another app of his. Old records keep their key and show the new app.
    public static let replaced = ["packtrack": "orderjourney", "apnea": "breathcold"]
    /// CountDown is a real app since 26 Dec 2026. Until a version of it answers this link, the web page opens instead.
    public static let countdownOpen = "amscountdown://"
    /// His newest apps by their address, with their page number in TestFlight (0.6.5, 0.6.6).
    public static let testFlight = [
        "amstryit://": "6854500249", "amsformcheck://": "6854501801", "amsplaces://": "6854505600",
        "amspaperin://": "6854507457", "amspodcastnotes://": "6854498002", "amshomewatch://": "6854504981",
        "amsgarage://": "6852363655", "amsgolf://": "6852337855", "amsjustincase://": "6852370875", "amsreuse://": "6854246992",
    ]
    /// The page to open when nothing on the device answers `link`; nil = none.
    public static func fallback(_ link: String) -> String? {
        if let id = testFlight.first(where: { link.hasPrefix($0.key) })?.value { return "itms-beta://beta.itunes.apple.com/v1/app/" + id }
        return link.hasPrefix(countdownOpen) ? "https://marsch124.github.io/AMS-CountDown/" : nil
    }
    /// What "Test all links" says about an app that does not answer: where its button leads instead.
    public static func standIn(_ link: String) -> String {
        guard let page = fallback(link) else { return "Not here" }
        return page.hasPrefix("itms-beta") ? "TestFlight" : "Web page"
    }
    /// An address saved by an older version, as it is today (0.6.4). Any other address stays as it is.
    public static func currentLink(_ link: String) -> String {
        if link.hasPrefix("https://marsch124.github.io/AMS-PackTrack") { return "amsorderjourney://" }
        if link.hasPrefix("https://marsch124.github.io/AMS-CountDown") { return countdownOpen }
        if link.hasPrefix("amsapnea:") { return "amsbreathcold://apnea" }
        return link
    }

    /// Each app's course (0.3): an interactive page with a practice screen, from the Apps Overview list
    /// (Tools/catalog.py, its tour lines). Apple's own apps have none.
    public static let courses: [String: String] = [
        "paragon": "G6GJkFhwSiYCFgZPCLGzKa", "tracking": "SnQp9wQLrdGd9eCYsJzADQ", "morning": "1PWkXsNjFj22m2xm81eFrt",
        "steward": "GdymmwGbU67e9fCg4796Dp", "triathlon": "8rLownadXakfs4pMQhpstf", "health": "3ojFo1fqx25Jr979TQY2nK",
        "subscriptions": "8ysK1Z6uonbaXmAELTg9Xf", "reading": "JD2od3Mi35gxhsLJpxggu3", "ferment": "UYUhghCW7xmcPpU9xtuCVs",
        "seedboard": "AnaUyTt4xRMCaiTzk9w84i", "countdown": "CYQ1T4faX7JS7yqmwbhFNq",
        "big12s": "LRDJ9gb9S5mR1yu4vncMax", "workout": "L6QtPx64LCCaftQnrr4pjf", "shopping": "DHhUNRoZeieDAjxbiGGPeL",
        "packing": "PEJ3eGyM4p625Cj6kZYQU2", "watchlater": "P5Mv3cJ29Rzfr8tDxLEWzD",
        "divelog": "X4TUBJ5mCjo9d6M7toztSQ",
    ].mapValues { "https://claude.ai/artifact/" + $0 }
    /// Walk Through's own course.
    public static let ownCourse = "https://claude.ai/artifact/Uxt3wZUcDgyFgD4Dov9Aoq"
    /// Fantastical's link for today (0.4).
    public static let fantasticalToday = "x-fantastical3://show?date=today"
    /// Garmin Connect's link (0.4): opening it lets the watch's night reach Apple Health.
    public static let garminOpen = "gcm-ciq://"
    /// AMS Instructions' link (0.4.1): the app got its own address in its build of 8 Dec 2026.
    public static let instructionsOpen = "amsinstructions://"
    /// AMS Stop Complaining's link (0.5.1): 21 days without complaining.
    public static let stopOpen = "amsstop://"
    public static let fantasticalTomorrow = "x-fantastical3://show?date=tomorrow"
    /// "Calendar steps open: Fantastical" (0.4, Settings): an Apple Calendar address becomes Fantastical on today —
    /// in the evening on tomorrow (an evening calendar step looks at tomorrow). Any other address stays as it is.
    public static func calendarLink(_ link: String, fantastical: Bool, evening: Bool = false) -> String {
        guard fantastical, link.hasPrefix("calshow:") else { return link }
        return evening ? fantasticalTomorrow : fantasticalToday
    }
    /// The address a step really opens (0.5): Calendar may become Fantastical (see `calendarLink`), and in the
    /// MORNING Tracking's Today becomes Yesterday — a morning step fills in what last evening forgot.
    public static func stepLink(_ link: String, fantastical: Bool, part: PartOfDay) -> String {
        let l = calendarLink(link, fantastical: fantastical, evening: part == .evening)
        if part == .morning, l == "amstracking://today" { return "amstracking://yesterday" }
        return l
    }
    /// The apps his week plan's steps open, each once, in catalog order (0.5: the daily link check looks at these).
    public static func appsInPlan(_ data: WalkData) -> [AppEntry] {
        let used = Set(data.week.lists.values.compactMap { data.list($0) }.flatMap { data.steps(of: $0) }
            .filter { !$0.link.isEmpty }.map(\.app))
        return all.filter { used.contains($0.key) }
    }
    /// "Not answering its link: Tracking." — nil when every app answers (0.5).
    public static func linkWarning(_ silent: [AppEntry]) -> String? {
        guard !silent.isEmpty else { return nil }
        let names = silent.map(\.name).joined(separator: ", ")
        let one = silent.count == 1
        return (one ? "Not answering its link: " : "Not answering their links: ") + names
            + (one ? ". Its steps open nothing until the app is installed or updated." : ". Their steps open nothing until the apps are installed or updated.")
            + " Settings \u{203A} Test all links shows more."
    }
    /// A step without an app, or with an app of his own.
    public static let plainSymbol = "checkmark.seal.fill"
    public static let plainHex = "6B5B95"
}

public extension AppEntry {
    /// The app's course address, or nil when it has none (Calendar, Weather, Apple Health).
    var course: String? { AppCatalog.courses[key] }
}

public extension Step {
    /// The symbol and colour the step shows everywhere: the app's own, or the step's own for a free step.
    var shownSymbol: String { symbol.isEmpty ? (AppCatalog.entry(app)?.symbol ?? AppCatalog.plainSymbol) : symbol }
    var shownHex: String { colour.isEmpty ? (AppCatalog.entry(app)?.hex ?? AppCatalog.plainHex) : colour }
    var appName: String { AppCatalog.entry(app)?.name ?? "" }
    /// "Open PARAGON" — the words on the main button. A step with nothing to open says "Done".
    var openWords: String {
        if link.isEmpty { return "Done" }
        let n = appName.isEmpty ? title : appName
        return n.isEmpty ? "Open" : "Open \(n)"
    }
}

// MARK: - Tiles

/// Where a tile's figures come from. Shown in How it works so nobody wonders why a tile only says "Open".
public enum TileSource: String, Equatable {
    /// From the iPhone itself (calendar, weather, Apple Health): figures from the first version on.
    case phone
    /// From another AMS app: figures arrive when that app starts sharing them.
    case app
}

public struct TileEntry: Equatable, Identifiable {
    public var key: String
    public var name: String
    /// The app the tile opens (`AppCatalog`).
    public var app: String
    public var symbol: String
    public var hex: String
    public var source: TileSource
    public var id: String { key }
}

public enum TileCatalog {
    public static let all: [TileEntry] = [
        TileEntry(key: "wealth", name: "Wealth", app: "steward", symbol: "chart.line.uptrend.xyaxis", hex: "2E9E5B", source: .app),
        TileEntry(key: "budget", name: "Budget", app: "steward", symbol: "chart.pie.fill", hex: "2E9E5B", source: .app),
        TileEntry(key: "calendar", name: "Calendar", app: "calendar", symbol: "calendar", hex: "E0453A", source: .phone),
        TileEntry(key: "tasks", name: "Tasks", app: "paragon", symbol: "list.bullet.rectangle.fill", hex: "E8604C", source: .app),
        TileEntry(key: "habits", name: "Habits", app: "tracking", symbol: "checkmark.circle.fill", hex: "7A5AF8", source: .app),
        TileEntry(key: "sleep", name: "Sleep", app: "morning", symbol: "bed.double.fill", hex: "E58A2E", source: .phone),
        TileEntry(key: "training", name: "Training", app: "triathlon", symbol: "figure.run", hex: "F0792A", source: .app),
        TileEntry(key: "weather", name: "Weather", app: "weather", symbol: "cloud.sun.fill", hex: "4A9BE8", source: .phone),
        TileEntry(key: "packtrack", name: "Order Journey", app: "orderjourney", symbol: "box.truck.fill", hex: "CC5A71", source: .app),
        TileEntry(key: "countdown", name: "CountDown", app: "countdown", symbol: "hourglass", hex: "C2378A", source: .app),
        TileEntry(key: "subscriptions", name: "Subscriptions", app: "subscriptions", symbol: "arrow.triangle.2.circlepath", hex: "8E4FD0", source: .app),
        TileEntry(key: "health", name: "Health Mgt", app: "health", symbol: "heart.text.square.fill", hex: "D9506E", source: .app),
        TileEntry(key: "reading", name: "Reading", app: "reading", symbol: "book.fill", hex: "7A8F2A", source: .app),
        TileEntry(key: "ferment", name: "Ferment Log", app: "ferment", symbol: "waterbottle.fill", hex: "C9A227", source: .app),
        TileEntry(key: "complaints", name: "Complaint-free", app: "stopcomplaining", symbol: "circle.circle.fill", hex: "AF52DE", source: .app),
        TileEntry(key: "seedboard", name: "Seedboard", app: "seedboard", symbol: "leaf.fill", hex: "5FA83A", source: .app),
        // 0.6: the live Board — Big 12S sends its figures; body and daylight come from this iPhone.
        TileEntry(key: "big12s", name: "Big 12S", app: "big12s", symbol: "book.closed.fill", hex: "3B3FA8", source: .app),
        TileEntry(key: "steps", name: "Steps", app: "applehealth", symbol: "figure.walk", hex: "E0356B", source: .phone),
        TileEntry(key: "move", name: "Move", app: "applehealth", symbol: "flame.fill", hex: "E0356B", source: .phone),
        TileEntry(key: "heart", name: "Heart", app: "applehealth", symbol: "heart.fill", hex: "E0356B", source: .phone),
        TileEntry(key: "daylight", name: "Daylight", app: "weather", symbol: "sun.max.fill", hex: "4A9BE8", source: .phone),
    ]
    /// The tiles 0.6 brought: put once at the end of both Boards he already had, so he sees them (he can hide them).
    public static let new06 = ["big12s", "steps", "move", "heart", "daylight"]
    public static func entry(_ key: String) -> TileEntry? { all.first { $0.key == key } }
    /// The tile's colour is ALWAYS its app's colour (0.2, his pick): one app, one colour, everywhere.
    public static func hex(_ t: TileEntry) -> String { AppCatalog.entry(t.app)?.hex ?? t.hex }
}

// MARK: - Figures from his other apps (0.2)

/// What another AMS app leaves for Walk Through: one small JSON file per tile in the folder
/// `Glance/` of Walk Through's iCloud container (Documents/Glance/<tile>.json). The contract, for the other apps:
/// `{"tile":"tasks","figure":"4 tomorrow","line":"3 picked","bar":0.75,"dots":[4,3],"week":[1,2,3,2,4,3,4],
///   "doneToday":false,"nothingOpen":false,"updated":"2026-12-08T20:15:00Z"}` — everything but tile/figure may be left out.
public struct GlanceFile: Codable, Equatable {
    public var tile: String
    public var figure: String
    public var line: String
    public var bar: Double?
    public var dots: [Int]?
    public var week: [Double]?
    /// The thing the step stands for was already done today in that app (a step with this tile ticks itself).
    public var doneToday: Bool
    public var nothingOpen: Bool
    public var updated: Date?
    /// 0.6: something waits for him in that app right now — the tile says "Needs you" and moves to the top.
    public var needsYou: Bool
    /// 0.6: the change since yesterday in plain words ("+2 400 kr") and its direction.
    public var change: String
    public var trend: Trend?
    /// 0.6: up to five short lines for the card a tap on the tile opens.
    public var details: [String]
    /// 0.6: from this moment on it needs him (a dose at 08:00), even if the app was not opened since.
    public var needsYouFrom: Date?
    /// 0.6: the local day ("2026-12-21") the figures are for; a file from an earlier day no longer speaks for today.
    public var day: String
    enum CodingKeys: String, CodingKey { case tile, figure, line, bar, dots, week, doneToday, nothingOpen, updated, needsYou, change, trend, details, needsYouFrom, day }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        tile = try c.decode(String.self, forKey: .tile); figure = try c.decode(String.self, forKey: .figure)
        line = (try? c.decode(String.self, forKey: .line)) ?? ""
        bar = try? c.decode(Double.self, forKey: .bar); dots = try? c.decode([Int].self, forKey: .dots); week = try? c.decode([Double].self, forKey: .week)
        doneToday = (try? c.decode(Bool.self, forKey: .doneToday)) ?? false; nothingOpen = (try? c.decode(Bool.self, forKey: .nothingOpen)) ?? false
        needsYou = (try? c.decode(Bool.self, forKey: .needsYou)) ?? false
        change = (try? c.decode(String.self, forKey: .change)) ?? ""
        trend = (try? c.decode(String.self, forKey: .trend)).flatMap(Trend.init(rawValue:))
        details = Array(((try? c.decode([String].self, forKey: .details)) ?? []).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.prefix(5))
        let frac = ISO8601DateFormatter(); frac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        func time(_ k: CodingKeys) -> Date? { (try? c.decode(String.self, forKey: k)).flatMap { ISO8601DateFormatter().date(from: $0) ?? frac.date(from: $0) } }
        updated = time(.updated); needsYouFrom = time(.needsYouFrom)
        day = (try? c.decode(String.self, forKey: .day)) ?? ""
    }
    public init(tile: String, figure: String, line: String = "", bar: Double? = nil, dots: [Int]? = nil, week: [Double]? = nil,
                doneToday: Bool = false, nothingOpen: Bool = false, updated: Date? = nil,
                needsYou: Bool = false, change: String = "", trend: Trend? = nil, details: [String] = []) {
        self.tile = tile; self.figure = figure; self.line = line; self.bar = bar; self.dots = dots; self.week = week
        self.doneToday = doneToday; self.nothingOpen = nothingOpen; self.updated = updated
        self.needsYou = needsYou; self.change = change; self.trend = trend; self.details = details
        self.needsYouFrom = nil; self.day = ""
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(tile, forKey: .tile); try c.encode(figure, forKey: .figure); try c.encode(line, forKey: .line)
        try c.encodeIfPresent(bar, forKey: .bar); try c.encodeIfPresent(dots, forKey: .dots); try c.encodeIfPresent(week, forKey: .week)
        try c.encode(doneToday, forKey: .doneToday); try c.encode(nothingOpen, forKey: .nothingOpen)
        try c.encode(needsYou, forKey: .needsYou); try c.encode(change, forKey: .change); try c.encodeIfPresent(trend?.rawValue, forKey: .trend)
        try c.encode(details, forKey: .details)
        try c.encodeIfPresent(updated.map { ISO8601DateFormatter().string(from: $0) }, forKey: .updated)
        try c.encodeIfPresent(needsYouFrom.map { ISO8601DateFormatter().string(from: $0) }, forKey: .needsYouFrom)
        if !day.isEmpty { try c.encode(day, forKey: .day) }
    }
    /// Older than this, a file's figures are not shown (the other app has not been opened for a long time).
    public static let freshFor: TimeInterval = 36 * 3600

    /// The reading for the tile, or nil when it is stale, empty or for an unknown tile.
    public func reading(now: Date) -> TileReading? {
        guard TileCatalog.entry(tile) != nil, !figure.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        if let u = updated, now.timeIntervalSince(u) > GlanceFile.freshFor { return nil }
        var g = TileGraphic.none
        if let b = bar { g = .bar(min(1, max(0, b))) } else if let d = dots, d.count == 2 { g = .dots(total: max(0, d[0]), filled: max(0, min(d[0], d[1]))) }
        else if let w = week, w.count > 1 { g = .spark(w) }
        // doneToday counts only when the file was written today (0.5.1): yesterday's "done" must not tick today's step.
        // The day turns at 04:00, so tonight's check written at 22:00 still counts for an evening walk-through run at 00:30.
        let shift: TimeInterval = -4 * 3600
        let doneNow = doneToday && updated.map { Calendar.current.isDate($0.addingTimeInterval(shift), inSameDayAs: now.addingTimeInterval(shift)) } == true
        // 0.6: a file written for an earlier day shows its figure, but says so, and neither lights up nor ticks nor compares.
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.calendar = Calendar(identifier: .gregorian); f.dateFormat = "yyyy-MM-dd"
        // The walk day turns at 04:00 (as for doneToday), so a file of 22:00 still counts at 00:30.
        let oldDay = !day.isEmpty && day < f.string(from: now.addingTimeInterval(shift))
        let yesterday = f.string(from: now.addingTimeInterval(shift - 86400))
        var r = TileReading(figure: figure, line: oldDay ? (day == yesterday ? "from yesterday" : "older figures") + " \u{00B7} open the app" : line, graphic: g,
                            nothingOpen: !oldDay && (nothingOpen || doneNow), updated: updated ?? now, week: Array((week ?? []).suffix(7)))
        if !oldDay {
            r.needsYou = needsYou; r.needsYouFrom = needsYouFrom
            r.change = change.trimmingCharacters(in: .whitespaces); r.trend = r.change.isEmpty ? nil : (trend ?? .flat)
        }
        r.details = details
        return r
    }
}

/// The small picture on a tile.
public enum TileGraphic: Equatable {
    case none
    /// A bar filled 0…1.
    case bar(Double)
    /// A row of dots, the first `filled` of them full.
    case dots(total: Int, filled: Int)
    /// A small line of values, oldest first.
    case spark([Double])
    /// A day from 06:00 to 22:00 with blocks, each 0…1 of that stretch.
    case strip([ClosedRange<Double>])
}

/// What a tile shows right now. `figure` empty = no figures yet: the tile shows its name and "Open" only.
public struct TileReading: Equatable {
    public var figure: String
    public var line: String
    public var graphic: TileGraphic
    /// Nothing is open in that app right now — a step with this tile ticks itself.
    public var nothingOpen: Bool
    public var updated: Date?
    /// Seven values, oldest first, for the small 7-day line (0.2); empty = none.
    public var week: [Double]
    /// 0.6: the seven values are the NEXT seven days (calendar, weather), not the last seven.
    public var weekAhead = false
    /// 0.6: the first of those next seven days (tomorrow on the evening Board).
    public var weekStart: Date?
    /// 0.6: from this moment the tile needs him — checked when it is drawn, so it lights up on time.
    public var needsYouFrom: Date?
    /// Needs you right now.
    public func needsYou(at now: Date) -> Bool { needsYou || (needsYouFrom.map { now >= $0 } ?? false) }
    /// Invented figures (the "Example figures" switch, the pictures): the tile says "Demo" (0.2).
    public var demo: Bool
    /// 0.6 (the live Board): something waits for him there now; the change since yesterday; lines for the tap card.
    public var needsYou = false
    public var change = ""
    public var trend: Trend?
    public var details: [String] = []
    public init(figure: String = "", line: String = "", graphic: TileGraphic = .none, nothingOpen: Bool = false, updated: Date? = nil,
                week: [Double] = [], demo: Bool = false) {
        self.figure = figure; self.line = line; self.graphic = graphic; self.nothingOpen = nothingOpen; self.updated = updated
        self.week = week; self.demo = demo
    }
    public static let empty = TileReading()
    /// The same reading with its change since yesterday (0.6).
    public func with(change: (String, Trend)?) -> TileReading {
        guard let change else { return self }
        var r = self; r.change = change.0; r.trend = change.1; return r
    }
    public var hasFigures: Bool { !figure.isEmpty }
}

// MARK: - Making a tile from the iPhone's own figures (pure, so it is tested)

public struct DayEvent: Equatable {
    public var title: String
    public var start: Date
    public var end: Date
    public var allDay: Bool
    public init(title: String, start: Date, end: Date, allDay: Bool = false) { self.title = title; self.start = start; self.end = end; self.allDay = allDay }
}

public enum TileMaker {
    /// The calendar tile for one day: "3 events", "first 09:00 Dentist", blocks between 06:00 and 22:00.
    /// `dayWord` is "today" or "tomorrow".
    public static func calendar(events: [DayEvent], dayStart: Date, dayWord: String, calendar: Calendar = .current, now: Date = Date()) -> TileReading {
        let timed = events.filter { !$0.allDay }.sorted { $0.start < $1.start }
        let n = events.count
        guard n > 0 else { return TileReading(figure: "Free", line: "nothing \(dayWord)", graphic: .strip([]), nothingOpen: true, updated: now) }
        let from = dayStart.addingTimeInterval(6 * 3600), span = 16.0 * 3600
        let blocks: [ClosedRange<Double>] = timed.compactMap { e in
            let a = max(0, min(1, e.start.timeIntervalSince(from) / span)), b = max(0, min(1, e.end.timeIntervalSince(from) / span))
            return b > a ? a...b : nil
        }
        var line = "all day"
        if let first = timed.first {
            let c = calendar.dateComponents([.hour, .minute], from: first.start)
            line = String(format: "first %02d:%02d ", c.hour ?? 0, c.minute ?? 0) + first.title
        } else if let first = events.first { line = "all day: " + first.title }
        return TileReading(figure: n == 1 ? "1 event" : "\(n) events", line: line, graphic: .strip(blocks), nothingOpen: false, updated: now)
    }

    /// The sleep tile: "6 h 20" against the goal.
    public static func sleep(minutes: Int?, goalMinutes: Int = 360, now: Date = Date()) -> TileReading {
        guard let m = minutes, m > 0 else { return .empty }
        let goal = max(1, goalMinutes)
        let goalWords = goal % 60 == 0 ? "\(goal / 60) h" : "\(goal / 60) h \(goal % 60)"
        return TileReading(figure: "\(m / 60) h \(String(format: "%02d", m % 60))", line: "last night \u{00B7} goal \(goalWords)",
                           graphic: .bar(min(1, Double(m) / Double(goal))), nothingOpen: false, updated: now)
    }

    /// The weather tile: "−2° / 3°", "snow 14–17". `wetHours` = the hours of the day (0…23) with rain or snow.
    public static func weather(low: Double, high: Double, wetHours: [Int], snow: Bool, dayWord: String, now: Date = Date()) -> TileReading {
        func deg(_ v: Double) -> String { let r = Int(v.rounded()); return (r < 0 ? "\u{2212}\(-r)" : "\(r)") + "\u{00B0}" }
        let hours = wetHours.sorted()
        var line = "dry \(dayWord)"
        if let a = hours.first, let b = hours.last { line = "\(snow ? "snow" : "rain") \(a)\u{2013}\(b + 1)" }
        let blocks: [ClosedRange<Double>] = runs(of: hours).compactMap { r in
            let a = max(0, min(1, (Double(r.lowerBound) - 6) / 16)), b = max(0, min(1, (Double(r.upperBound) + 1 - 6) / 16))
            return b > a ? a...b : nil
        }
        return TileReading(figure: "\(deg(low)) / \(deg(high))", line: line, graphic: .strip(blocks), nothingOpen: false, updated: now)
    }
    /// Hours that follow each other become one stretch: [14,15,16,20] → 14…16, 20…20.
    static func runs(of hours: [Int]) -> [ClosedRange<Int>] {
        var out: [ClosedRange<Int>] = []
        for h in hours {
            if let last = out.last, h == last.upperBound + 1 { out[out.count - 1] = last.lowerBound...h } else if out.last?.contains(h) != true { out.append(h...h) }
        }
        return out
    }
}
