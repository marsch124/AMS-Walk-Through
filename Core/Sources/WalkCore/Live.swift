import Foundation

// 0.6 — the live Board (his picks of 21 Dec 2026): a Now strip on top, body tiles from Apple Health, a Daylight
// tile, "Needs you" tiles first, the walk-through's progress, the change since yesterday on each tile and a card
// with details on a tap. Everything that decides a word or a number lives here, so it is tested.

/// Which way a figure moved since yesterday.
public enum Trend: String, Codable, Equatable {
    case up, down, flat
    /// The SF Symbol drawn before the change.
    public var symbol: String { self == .up ? "arrow.up" : self == .down ? "arrow.down" : "equal" }
}

/// "+12 min", "−1 200 steps": the change since yesterday in plain words.
public enum Change {
    /// Thin-space thousands ("1 200"), the way Sweden writes them.
    public static func grouped(_ v: Int) -> String {
        let s = String(abs(v)), n = s.count
        var out = ""
        for (i, ch) in s.enumerated() { if i > 0, (n - i) % 3 == 0 { out += "\u{202F}" }; out.append(ch) }
        return out
    }
    public static func count(_ now: Int?, _ before: Int?, unit: String) -> (String, Trend)? {
        guard let now, let before else { return nil }
        let d = now - before
        if d == 0 { return ("same as yesterday", .flat) }
        return ((d > 0 ? "+" : "\u{2212}") + grouped(d) + (unit.isEmpty ? "" : " " + unit), d > 0 ? .up : .down)
    }
    /// Minutes as "+12 min" or "−1 h 05".
    public static func minutes(_ now: Int?, _ before: Int?) -> (String, Trend)? {
        guard let now, let before else { return nil }
        let d = now - before, a = abs(d)
        if d == 0 { return ("same as yesterday", .flat) }
        let words = a >= 60 ? "\(a / 60) h \(String(format: "%02d", a % 60))" : "\(a) min"
        return ((d > 0 ? "+" : "\u{2212}") + words, d > 0 ? .up : .down)
    }
}

// MARK: - Body tiles (Apple Health, on this iPhone)

public enum BodyTiles {
    /// Steps so far today. The change compares with yesterday UP TO THE SAME TIME (a whole day would make every
    /// morning a big minus). `week` = thousands per day, oldest first, today last.
    public static func steps(today: Int?, yesterdaySoFar: Int?, yesterday: Int?, week: [Double], now: Date = Date()) -> TileReading {
        guard let today else { return .empty }
        var r = TileReading(figure: Change.grouped(today), line: "steps today", graphic: .bar(min(1, Double(today) / 10_000)), updated: now, week: week)
        let full = week.dropLast()
        r.details = ["Steps so far today: \(Change.grouped(today))"]
            + (yesterdaySoFar.map { ["Yesterday by this time: \(Change.grouped($0))"] } ?? [])
            + (yesterday.map { ["Yesterday, the whole day: \(Change.grouped($0))"] } ?? [])
            + (full.count == 6 ? ["Average of the 6 days before: \(Change.grouped(Int((full.reduce(0, +) / 6 * 1000).rounded())))"] : [])
        return r.with(change: Change.count(today, yesterdaySoFar, unit: "steps"))
    }
    /// The move ring: active calories against his goal.
    /// `yesterday` = active kcal yesterday up to the same time.
    public static func move(kcal: Int?, goal: Int?, yesterday: Int?, week: [Double], now: Date = Date()) -> TileReading {
        guard let kcal else { return .empty }
        let g = max(1, goal ?? 0)
        let line = goal.map { "of \($0) kcal goal" } ?? "active kcal today"
        var r = TileReading(figure: "\(kcal) kcal", line: line, graphic: goal == nil ? .none : .bar(min(1, Double(kcal) / Double(g))),
                            nothingOpen: goal.map { kcal >= $0 } ?? false, updated: now, week: week)
        r.details = ["Active today: \(kcal) kcal"] + (goal.map { ["Move goal: \($0) kcal (\(Int((Double(kcal) / Double(g) * 100).rounded())) %)"] } ?? [])
            + (yesterday.map { ["Yesterday by this time: \($0) kcal"] } ?? [])
        return r.with(change: Change.count(kcal, yesterday, unit: "kcal"))
    }
    /// Resting pulse and heart-rate variability (HRV).
    /// `fromYesterday`: today has no resting pulse yet, so yesterday's is shown — and the line says so.
    public static func heart(resting: Int?, restingYesterday: Int?, hrv: Int?, week: [Double], fromYesterday: Bool = false, now: Date = Date()) -> TileReading {
        guard let resting else { return .empty }
        let word = fromYesterday ? "yesterday" : "resting"
        var r = TileReading(figure: "\(resting) bpm", line: hrv.map { "\(word) \u{00B7} HRV \($0) ms" } ?? (fromYesterday ? "resting, yesterday" : "resting pulse"), updated: now, week: week)
        r.details = ["Resting pulse: \(resting) bpm"] + (restingYesterday.map { ["Yesterday: \($0) bpm"] } ?? []) + (hrv.map { ["Heart-rate variability (HRV): \($0) ms"] } ?? [])
        return r.with(change: Change.count(resting, restingYesterday, unit: "bpm"))
    }
}

// MARK: - Daylight (worked out on the iPhone from the rough place; nothing is sent anywhere)

public enum Daylight {
    /// Sunrise and sunset on `day` (NOAA's sun formula, about a minute exact). Nil in polar night or midnight sun.
    public static func sun(on day: Date, latitude: Double, longitude: Double, calendar: Calendar = .current) -> (rise: Date, set: Date)? {
        var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(identifier: "UTC")!
        let local = calendar.dateComponents([.year, .month, .day], from: day)
        guard let noonUTC = utc.date(from: DateComponents(year: local.year, month: local.month, day: local.day, hour: 12)) else { return nil }
        let n = noonUTC.timeIntervalSince1970 / 86400 + 2440587.5 - 2451545.0 + 0.0008
        let jStar = n - longitude / 360
        let m = (357.5291 + 0.98560028 * jStar).truncatingRemainder(dividingBy: 360) * .pi / 180
        let c = 1.9148 * sin(m) + 0.02 * sin(2 * m) + 0.0003 * sin(3 * m)
        let lambda = ((m * 180 / .pi) + c + 180 + 102.9372).truncatingRemainder(dividingBy: 360) * .pi / 180
        let transit = 2451545.0 + jStar + 0.0053 * sin(m) - 0.0069 * sin(2 * lambda)
        let decl = asin(sin(lambda) * sin(23.4397 * .pi / 180))
        let phi = latitude * .pi / 180
        let cosW = (sin(-0.833 * .pi / 180) - sin(phi) * sin(decl)) / (cos(phi) * cos(decl))
        guard cosW > -1, cosW < 1 else { return nil }
        let w = acos(cosW) * 180 / .pi
        func date(_ j: Double) -> Date { Date(timeIntervalSince1970: (j - 2440587.5) * 86400) }
        return (date(transit - w / 360), date(transit + w / 360))
    }
    /// The Daylight tile: "6 h 18 of light", "up 08:41 · down 14:59", change against yesterday.
    public static func reading(day: Date, latitude: Double, longitude: Double, calendar: Calendar = .current, now: Date = Date(), tomorrow: Bool = false) -> TileReading {
        guard let today = sun(on: day, latitude: latitude, longitude: longitude, calendar: calendar) else { return .empty }
        let minutes = Int((today.set.timeIntervalSince(today.rise) / 60).rounded())
        let before = calendar.date(byAdding: .day, value: -1, to: day).flatMap { sun(on: $0, latitude: latitude, longitude: longitude, calendar: calendar) }
        let beforeMinutes = before.map { Int(($0.set.timeIntervalSince($0.rise) / 60).rounded()) }
        let week: [Double] = (0..<7).reversed().compactMap { back in
            calendar.date(byAdding: .day, value: -back, to: day).flatMap { sun(on: $0, latitude: latitude, longitude: longitude, calendar: calendar) }
                .map { $0.set.timeIntervalSince($0.rise) / 3600 }
        }
        let f = DateFormatter(); f.calendar = calendar; f.timeZone = calendar.timeZone; f.locale = Locale(identifier: "en_GB"); f.dateFormat = "HH:mm"
        var r = TileReading(figure: "\(minutes / 60) h \(String(format: "%02d", minutes % 60))", line: (tomorrow ? "tomorrow: " : "") + "up \(f.string(from: today.rise)) \u{00B7} down \(f.string(from: today.set))",
                            graphic: .bar(Double(minutes) / 1440), updated: now, week: week.count == 7 ? week : [])
        r.details = ["Sunrise \(f.string(from: today.rise)), sunset \(f.string(from: today.set))", "Daylight: \(r.figure)"]
        if let b = beforeMinutes {
            let d = minutes - b
            r.details.append(d == 0 ? "As long as yesterday" : d > 0 ? "\(d) min more light than yesterday" : "\(-d) min less light than yesterday")
        }
        return r.with(change: Change.minutes(minutes, beforeMinutes))
    }
}

// MARK: - The Now strip

/// One short item in the strip at the top of the Board.
public struct NowItem: Equatable, Identifiable {
    public enum Kind: String { case event, rain, snow, dry, sun }
    public var kind: Kind
    public var text: String
    public var id: String { kind.rawValue + text }
    public init(_ kind: Kind, _ text: String) { self.kind = kind; self.text = text }
}

public enum NowStrip {
    /// "in 42 min", "in 2 h 10", "now".
    public static func until(_ date: Date, from now: Date) -> String {
        let m = Int((date.timeIntervalSince(now) / 60).rounded(.up))
        if m <= 0 { return "now" }
        return m < 60 ? "in \(m) min" : "in \(m / 60) h \(String(format: "%02d", m % 60))"
    }
    /// At most three items: the next event today, rain or snow in the next hours, the next sunrise or sunset.
    /// `wetHours` = today's hours (0…23) with rain or snow; `snow` = it falls as snow.
    public static func items(now: Date, events: [DayEvent], wetHours: [Int]?, snow: Bool, sun: (rise: Date, set: Date)?, calendar: Calendar = .current) -> [NowItem] {
        var out: [NowItem] = []
        let f = DateFormatter(); f.calendar = calendar; f.timeZone = calendar.timeZone; f.locale = Locale(identifier: "en_GB"); f.dateFormat = "HH:mm"
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
        if let running = events.filter({ !$0.allDay && $0.start <= now && $0.end > now }).sorted(by: { $0.end < $1.end }).first {
            out.append(NowItem(.event, "\(running.title) until \(f.string(from: running.end))"))
        } else if let next = events.filter({ !$0.allDay && $0.start > now && $0.start < endOfDay }).min(by: { $0.start < $1.start }) {
            out.append(NowItem(.event, "\(next.title) \(until(next.start, from: now))"))
        }
        if let wet = wetHours {
            let hour = calendar.component(.hour, from: now)
            let ahead = wet.filter { $0 >= hour }.sorted()
            let word = snow ? "Snow" : "Rain"
            if let first = ahead.first {
                var last = first
                for h in ahead.dropFirst() where h == last + 1 { last = h }
                let end = last >= 23 ? "midnight" : String(format: "%02d", last + 1) + ":00"
                out.append(NowItem(snow ? .snow : .rain, first == hour ? "\(word) now, until \(end)"
                                                                       : "\(word) from \(String(format: "%02d", first)):00"))
            } else {
                out.append(NowItem(.dry, "Dry for the rest of today"))
            }
        }
        if let s = sun {
            if now < s.rise { out.append(NowItem(.sun, "Sunrise \(f.string(from: s.rise))")) }
            else if now < s.set { out.append(NowItem(.sun, "Sunset \(f.string(from: s.set)), \(until(s.set, from: now))")) }
        }
        return out
    }
}

// MARK: - Order on the Board

public enum BoardOrder {
    /// "Needs you" tiles first, each group in his own order. His saved order itself is never changed.
    public static func shown(_ keys: [String], needsYou: (String) -> Bool) -> [String] {
        keys.filter(needsYou) + keys.filter { !needsYou($0) }
    }
}

public extension BoardPlan {
    /// Adds tiles at the end of both Boards, once: a tile already offered (on any device, the list syncs with
    /// the Board) is never put back, so a tile he hid stays hidden (0.6).
    func adding(_ keys: [String]) -> BoardPlan {
        let fresh = keys.filter { !offered.contains($0) }
        guard !fresh.isEmpty else { return self }
        var b = self
        let missing = fresh.filter { !tiles.contains($0) && !(evening ?? []).contains($0) }
        b.tiles += missing
        if let e = evening { b.evening = e + missing }
        b.offered += fresh
        return b
    }
}

// MARK: - The walk-through's progress on the Board

public struct WalkProgress: Equatable {
    public var done: Int
    public var skipped: Int
    public var total: Int
    /// The step waiting now ("" when finished).
    public var next: String
    public var finished: Bool
    /// "4 of 7 done · Next: PARAGON".
    public var words: String {
        let skip = skipped > 0 ? " \u{00B7} \(skipped) skipped" : ""
        if finished { return (skipped == 0 ? "All \(total) steps done" : "\(done) of \(total) done") + skip }
        return "\(done) of \(total) done" + skip + " \u{00B7} Next: \(next)"
    }
    public var share: Double { total == 0 ? 0 : Double(done) / Double(total) }
    public init(run: Run) {
        total = run.total
        done = run.record.results.filter { $0.state == .done || $0.state == .selfDone }.count
        skipped = run.record.results.filter { $0.state == .skipped }.count
        next = run.current.map { $0.app.isEmpty ? $0.title : (AppCatalog.entry($0.app)?.name ?? $0.title) } ?? ""
        finished = run.isFinished
    }
}
