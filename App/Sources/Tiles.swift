import SwiftUI
import WalkCore
import EventKit
import HealthKit
import CoreLocation

/// The moment the app works with. `-demoTime 2026-12-08T20:31` fixes it for pictures and screen tests.
enum AppClock {
    static let fixed: Date? = {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-demoTime"), i + 1 < args.count else { return nil }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return f.date(from: args[i + 1])
    }()
    static var now: Date { fixed ?? Date() }
}

/// Reads the figures for the tiles. Version 0.1: Calendar, Sleep and Weather come from the iPhone itself;
/// every other tile has no figures yet and shows its name and "Open".
/// Nothing is asked for by itself: each permission is asked only when he presses its "Allow" row in Settings.
@MainActor
final class TileCenter: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var readings: [String: TileReading] = [:]
    @Published private(set) var updated: Date?
    @Published private(set) var calendarAllowed = false
    @Published private(set) var weatherAllowed = false
    @Published var healthAsked = UserDefaults.standard.bool(forKey: "tiles.healthAsked")
    /// 0.6: the body tiles need more from Apple Health than sleep, so the Settings row asks once more.
    @Published var bodyAsked = UserDefaults.standard.bool(forKey: "tiles.bodyAsked")
    /// 0.6: what the Now strip is made from (the words are worked out each minute on screen).
    @Published private(set) var nowEvents: [DayEvent] = []
    @Published private(set) var nowWet: [Int]?
    @Published private(set) var nowSnow = false
    @Published private(set) var nowSun: (rise: Date, set: Date)?
    private var nowDay = Date.distantPast

    private let events = EKEventStore()
    private let health = HKHealthStore()
    private let location = CLLocationManager()
    private var lastPart: PartOfDay = .evening
    private var locationStatus: CLAuthorizationStatus = .notDetermined
    private var lastDay = WeekClock.now(Date()).day
    private let demo = Store.isDemo || Store.isUITesting

    override init() {
        super.init()
        location.delegate = self
        location.desiredAccuracy = kCLLocationAccuracyReduced
        refreshPermissions()
        if demo {
            for t in TileCatalog.all { readings[t.key] = .sampleLive(t.key, now: AppClock.now) }; updated = AppClock.now
            let n = AppClock.now
            nowEvents = [DayEvent(title: "Dentist", start: n.addingTimeInterval(42 * 60), end: n.addingTimeInterval(102 * 60))]
            nowWet = [Calendar.current.component(.hour, from: n) + 2]
            nowSun = Daylight.sun(on: n, latitude: 59.3, longitude: 18.1)
        }
    }

    /// "Example figures" in Settings (0.2): tiles without figures show invented ones, marked "Demo".
    @Published var examples = UserDefaults.standard.bool(forKey: "tiles.examples") {
        didSet { UserDefaults.standard.set(examples, forKey: "tiles.examples") }
    }

    /// 0.6 review: a tile from this iPhone that has no figures because its permission was never given.
    func needsPermission(_ key: String) -> Bool {
        guard !demo, !(readings[key]?.hasFigures ?? false) else { return false }
        switch key {
        case "steps", "move", "heart": return HKHealthStore.isHealthDataAvailable() && !bodyAsked
        case "sleep": return HKHealthStore.isHealthDataAvailable() && !healthAsked
        case "daylight", "weather": return !weatherAllowed
        case "calendar": return !calendarAllowed
        default: return false
        }
    }

    func reading(_ key: String, at now: Date = AppClock.now) -> TileReading {
        var r = readings[key] ?? .empty
        r.needsYou = r.needsYou(at: now)
        if !r.hasFigures, examples, !demo { var x = TileReading.sampleLive(key, now: AppClock.now); x.demo = true; x.nothingOpen = false; return x }
        return r
    }

    /// Figures his other apps leave in `Documents/Glance/` of this app's iCloud container (0.2; see `GlanceFile`).
    private func readGlances(now: Date) {
        let fm = FileManager.default
        guard let root = fm.url(forUbiquityContainerIdentifier: Store.containerID) else { return }
        let dir = root.appendingPathComponent("Documents/Glance")
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        guard let files = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { return }
        // 0.5.1: a file that went stale, was removed or broke no longer leaves its old figures (and its tick) behind.
        if !demo { for key in readings.keys where TileCatalog.entry(key)?.source == .app { readings[key] = nil } }
        for f in files {
            let name = f.lastPathComponent
            if name.hasPrefix("."), name.hasSuffix(".icloud") { try? fm.startDownloadingUbiquitousItem(at: f); continue }
            guard f.pathExtension == "json", let raw = try? Data(contentsOf: f),
                  let g = try? JSONDecoder().decode(GlanceFile.self, from: raw), let r = g.reading(now: now) else { continue }
            if TileCatalog.entry(g.tile)?.source == .app { readings[g.tile] = r }
        }
    }

    private func refreshPermissions() {
        calendarAllowed = EKEventStore.authorizationStatus(for: .event) == .fullAccess
        // The location answer is never asked for here: reading it waits for the location service on the main thread
        // (the app hung white at start). It arrives by itself in locationManagerDidChangeAuthorization.
        weatherAllowed = locationStatus == .authorizedWhenInUse || locationStatus == .authorizedAlways
    }

    // MARK: Asking (only from Settings)

    func allowCalendar() async {
        _ = try? await events.requestFullAccessToEvents()
        refreshPermissions(); await refresh(part: lastPart, day: lastDay)
    }
    func allowHealth() async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        let read: Set<HKObjectType> = [HKCategoryType(.sleepAnalysis), HKQuantityType(.stepCount), HKQuantityType(.activeEnergyBurned),
                                       HKQuantityType(.restingHeartRate), HKQuantityType(.heartRateVariabilitySDNN), HKObjectType.activitySummaryType()]
        try? await health.requestAuthorization(toShare: [], read: read)
        healthAsked = true; UserDefaults.standard.set(true, forKey: "tiles.healthAsked")
        bodyAsked = true; UserDefaults.standard.set(true, forKey: "tiles.bodyAsked")
        await refresh(part: lastPart, day: lastDay)
    }
    func allowWeather() {
        if locationStatus == .notDetermined { location.requestWhenInUseAuthorization() } else { location.requestLocation() }
    }

    // MARK: Reading

    /// Evening tiles look at the day after the walk-through's day, morning tiles at that day itself.
    /// `day` is the day the walk-through belongs to (at 01:00 on Wednesday that is still Tuesday).
    func refresh(part: PartOfDay, day: String) async {
        lastPart = part; lastDay = day
        guard !demo else { return }
        refreshPermissions()
        let now = Date(), cal = Calendar.current
        let slotDay = Day.date(day, calendar: cal) ?? cal.startOfDay(for: now)
        let dayStart = cal.startOfDay(for: part == .evening ? (cal.date(byAdding: .day, value: 1, to: slotDay) ?? slotDay) : slotDay)
        let ahead = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: dayStart).day ?? 0
        let word = part == .evening ? "tomorrow" : "today"

        readGlances(now: now)
        // 0.6 review: the Now card never keeps yesterday's forecast, sun or events (say with no internet after midnight).
        if nowDay != cal.startOfDay(for: now) { nowDay = cal.startOfDay(for: now); nowWet = nil; nowSnow = false; nowSun = nil; nowEvents = [] }
        if calendarAllowed {
            let end = cal.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
            let found = events.events(matching: events.predicateForEvents(withStart: dayStart, end: end, calendars: nil))
            let list = found.map { DayEvent(title: $0.title ?? "Event", start: $0.startDate, end: $0.endDate, allDay: $0.isAllDay) }
            var r = TileMaker.calendar(events: list, dayStart: dayStart, dayWord: word, now: now)
            // The 7-day line: events on each of the next seven days, from the tile's day on.
            r.week = (0..<7).map { i -> Double in
                guard let a = cal.date(byAdding: .day, value: i, to: dayStart), let b = cal.date(byAdding: .day, value: 1, to: a) else { return 0 }
                return Double(events.events(matching: events.predicateForEvents(withStart: a, end: b, calendars: nil)).count)
            }
            r.weekAhead = true; r.weekStart = dayStart
            readings["calendar"] = r
        }
        if healthAsked, HKHealthStore.isHealthDataAvailable() {
            var r = TileMaker.sleep(minutes: await sleepMinutes(day: slotDay), now: now)
            if r.hasFigures {
                // The 7-day line: the last seven nights, oldest first.
                var nights: [Double] = []
                for back in (0..<7).reversed() {
                    let d = cal.date(byAdding: .day, value: -back, to: slotDay) ?? slotDay
                    nights.append(Double(await sleepMinutes(day: d) ?? 0) / 60)
                }
                r.week = nights
                // 0.6: the change against the night before.
                if let a = nights.last, nights.count > 1, nights[nights.count - 2] > 0 {
                    r = r.with(change: Change.minutes(Int((a * 60).rounded()), Int((nights[nights.count - 2] * 60).rounded())))
                }
            }
            readings["sleep"] = r
        }
        if bodyAsked, HKHealthStore.isHealthDataAvailable() { await readBody(now: now) }
        if weatherAllowed {
            if place == nil { location.requestLocation() }
            if let p = place, let w = await weather(at: p, ahead: ahead, word: word, now: now) { readings["weather"] = w }
            if let p = place {
                // 0.6: daylight for the tile's day, and today's sun for the Now strip — worked out here, nothing is sent.
                readings["daylight"] = Daylight.reading(day: dayStart.addingTimeInterval(12 * 3600), latitude: p.latitude, longitude: p.longitude, now: now, tomorrow: part == .evening)
                nowSun = Daylight.sun(on: now, latitude: p.latitude, longitude: p.longitude)
            }
        }
        if calendarAllowed {
            let start = cal.startOfDay(for: now), end = cal.date(byAdding: .day, value: 1, to: start) ?? now
            nowEvents = events.events(matching: events.predicateForEvents(withStart: start, end: end, calendars: nil))
                .map { DayEvent(title: $0.title ?? "Event", start: $0.startDate, end: $0.endDate, allDay: $0.isAllDay) }
        }
        updated = now
    }

    /// Minutes asleep in the night that ended on the morning of the walk-through's day
    /// (the day before 15:00 → that day 15:00), sources laid over each other once.
    private func sleepMinutes(day: Date) async -> Int? {
        let cal = Calendar.current
        guard let to = cal.date(bySettingHour: 15, minute: 0, second: 0, of: day),
              let from = cal.date(byAdding: .day, value: -1, to: to) else { return nil }
        let asleep = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
        let query = HKSampleQueryDescriptor(predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: HKQuery.predicateForSamples(withStart: from, end: to))],
                                            sortDescriptors: [SortDescriptor(\.startDate)])
        guard let samples = try? await query.result(for: health) else { return nil }
        var total: TimeInterval = 0, coveredUntil = Date.distantPast
        for s in samples where asleep.contains(s.value) {
            let a = max(s.startDate, coveredUntil)
            if s.endDate > a { total += s.endDate.timeIntervalSince(a); coveredUntil = s.endDate }
        }
        return total > 0 ? Int(total / 60) : nil
    }

    // MARK: Body (0.6, Apple Health on this iPhone)

    private func readBody(now: Date) async {
        let cal = Calendar.current, today = cal.startOfDay(for: now)
        func day(_ back: Int) -> Date { cal.date(byAdding: .day, value: -back, to: today) ?? today }
        func sum(_ type: HKQuantityType, _ unit: HKUnit, from: Date, to: Date) async -> Int? {
            let d = HKStatisticsQueryDescriptor(predicate: .quantitySample(type: type, predicate: HKQuery.predicateForSamples(withStart: from, end: to)), options: .cumulativeSum)
            guard let v = try? await d.result(for: health)?.sumQuantity()?.doubleValue(for: unit) else { return nil }
            return Int(v.rounded())
        }
        func average(_ type: HKQuantityType, _ unit: HKUnit, from: Date, to: Date) async -> Int? {
            let d = HKStatisticsQueryDescriptor(predicate: .quantitySample(type: type, predicate: HKQuery.predicateForSamples(withStart: from, end: to)), options: .discreteAverage)
            guard let v = try? await d.result(for: health)?.averageQuantity()?.doubleValue(for: unit) else { return nil }
            return Int(v.rounded())
        }
        let steps = HKQuantityType(.stepCount), kcal = HKQuantityType(.activeEnergyBurned)
        var stepWeek: [Double] = [], kcalWeek: [Double] = []
        for back in (0..<7).reversed() {
            let a = day(back), b = back == 0 ? now : day(back - 1)
            stepWeek.append(Double(await sum(steps, .count(), from: a, to: b) ?? 0) / 1000)
            kcalWeek.append(Double(await sum(kcal, .kilocalorie(), from: a, to: b) ?? 0))
        }
        let stepsToday = await sum(steps, .count(), from: today, to: now)
        let sameTimeYesterday = day(1).addingTimeInterval(now.timeIntervalSince(today))
        readings["steps"] = BodyTiles.steps(today: stepsToday, yesterdaySoFar: await sum(steps, .count(), from: day(1), to: sameTimeYesterday),
                                            yesterday: await sum(steps, .count(), from: day(1), to: today), week: stepWeek, now: now)
        // The move goal comes from today's activity rings, when the watch has them.
        var goal: Int?
        var comps = cal.dateComponents([.era, .year, .month, .day], from: now); comps.calendar = cal
        let ring = HKActivitySummaryQueryDescriptor(predicate: HKQuery.predicate(forActivitySummariesBetweenStart: comps, end: comps))
        if let s = try? await ring.result(for: health).first { let g = s.activeEnergyBurnedGoal.doubleValue(for: .kilocalorie()); if g > 0 { goal = Int(g) } }
        readings["move"] = BodyTiles.move(kcal: await sum(kcal, .kilocalorie(), from: today, to: now), goal: goal,
                                          yesterday: await sum(kcal, .kilocalorie(), from: day(1), to: sameTimeYesterday), week: kcalWeek, now: now)
        let rest = HKQuantityType(.restingHeartRate), hrv = HKQuantityType(.heartRateVariabilitySDNN)
        var restWeek: [Double] = []
        for back in (0..<7).reversed() {
            if let v = await average(rest, .count().unitDivided(by: .minute()), from: day(back), to: back == 0 ? now : day(back - 1)) { restWeek.append(Double(v)) }
        }
        let bpm = HKUnit.count().unitDivided(by: .minute())
        let restYesterday = await average(rest, bpm, from: day(1), to: today)
        let restToday = await average(rest, bpm, from: today, to: now)   // the watch often writes it later in the day
        let hrvNow = await average(hrv, .secondUnit(with: .milli), from: now.addingTimeInterval(-24 * 3600), to: now)
        readings["heart"] = BodyTiles.heart(resting: restToday ?? restYesterday, restingYesterday: restToday == nil ? nil : restYesterday,
                                            hrv: hrvNow, week: restWeek.count == 7 ? restWeek : [], fromYesterday: restToday == nil, now: now)
    }

    // MARK: Weather (Open-Meteo, no account; only a rough place, rounded to about 10 km, is sent)

    private var place: CLLocationCoordinate2D? {
        get {
            let d = UserDefaults.standard
            guard d.object(forKey: "tiles.lat") != nil else { return nil }
            return CLLocationCoordinate2D(latitude: d.double(forKey: "tiles.lat"), longitude: d.double(forKey: "tiles.lon"))
        }
        set {
            guard let v = newValue else { return }
            UserDefaults.standard.set((v.latitude * 10).rounded() / 10, forKey: "tiles.lat")
            UserDefaults.standard.set((v.longitude * 10).rounded() / 10, forKey: "tiles.lon")
        }
    }
    private struct Forecast: Decodable {
        struct Daily: Decodable { var temperature_2m_max: [Double]; var temperature_2m_min: [Double] }
        struct Hourly: Decodable { var precipitation: [Double]; var snowfall: [Double] }
        var daily: Daily; var hourly: Hourly
    }
    private func weather(at p: CLLocationCoordinate2D, ahead: Int, word: String, now: Date) async -> TileReading? {
        let address = "https://api.open-meteo.com/v1/forecast?latitude=\(p.latitude)&longitude=\(p.longitude)&hourly=precipitation,snowfall&daily=temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=8"
        guard let url = URL(string: address), let (bytes, _) = try? await URLSession.shared.data(from: url),
              let f = try? JSONDecoder().decode(Forecast.self, from: bytes) else { return nil }
        guard (0...1).contains(ahead) else { return nil }
        let i = ahead
        guard f.daily.temperature_2m_max.count > i, f.daily.temperature_2m_min.count > i, f.hourly.precipitation.count >= (i + 1) * 24 else { return nil }
        // 0.6: today's wet hours for the Now strip (always today, also when the tile looks at tomorrow).
        if f.hourly.precipitation.count >= 24 {
            nowWet = (0..<24).filter { f.hourly.precipitation[$0] >= 0.2 }
            nowSnow = f.hourly.snowfall.count >= 24 && (nowWet ?? []).contains { f.hourly.snowfall[$0] > 0 }
        }
        let hours = (0..<24).filter { f.hourly.precipitation[i * 24 + $0] >= 0.2 }
        let snow = f.hourly.snowfall.count >= (i + 1) * 24 && hours.contains { f.hourly.snowfall[i * 24 + $0] > 0 }
        var r = TileMaker.weather(low: f.daily.temperature_2m_min[i], high: f.daily.temperature_2m_max[i], wetHours: hours, snow: snow, dayWord: word, now: now)
        // The 7-day line: the highest temperature of each of the seven days from the tile's day on.
        r.week = Array(f.daily.temperature_2m_max.dropFirst(i).prefix(7)); r.weekAhead = true
        r.weekStart = Calendar.current.date(byAdding: .day, value: ahead, to: Calendar.current.startOfDay(for: now))
        return r
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus      // inside this call the answer is already at hand
        Task { @MainActor in
            self.locationStatus = status
            self.refreshPermissions()
            if self.weatherAllowed { self.location.requestLocation() }
        }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let c = locations.last?.coordinate else { return }
        let lat = c.latitude, lon = c.longitude
        Task { @MainActor in
            self.place = CLLocationCoordinate2D(latitude: lat, longitude: lon)
            await self.refresh(part: self.lastPart, day: self.lastDay)
        }
    }
    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}

// MARK: - Drawing a tile

/// The small picture of a tile, in one colour on a faint track of the same colour.
struct TileGraphicView: View {
    var graphic: TileGraphic
    var colour: Color
    var track: Color
    var body: some View {
        switch graphic {
        case .none: EmptyView()
        case .bar(let p):
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(track)
                    Capsule().fill(colour).frame(width: max(8, g.size.width * min(1, max(0, p))))
                }
            }.frame(height: 9)
        case .dots(let total, let filled):
            // The dots shrink to fit: seven dots once ran out of a narrow card.
            let n = max(0, min(total, 10))
            // More than ten: ten dots stand for all of them, filled in the same share.
            let filled = total > 10 ? Int((Double(filled) / Double(total) * 10).rounded()) : filled
            GeometryReader { g in
                let gap: CGFloat = n > 5 ? 3 : 4
                let d = n > 0 ? max(3, min(9, (g.size.width - gap * CGFloat(n - 1)) / CGFloat(n))) : 9
                HStack(spacing: gap) {
                    ForEach(0..<n, id: \.self) { i in Circle().fill(i < filled ? colour : track).frame(width: d, height: d) }
                }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }.frame(height: 9)
        case .spark(let values):
            GeometryReader { g in
                let lo = values.min() ?? 0, hi = values.max() ?? 1, span = max(0.0001, hi - lo)
                Path { p in
                    for (i, v) in values.enumerated() {
                        let x = values.count > 1 ? g.size.width * CGFloat(i) / CGFloat(values.count - 1) : 0
                        let y = g.size.height * (1 - CGFloat((v - lo) / span)) * 0.86 + g.size.height * 0.07
                        if i == 0 { p.move(to: CGPoint(x: x, y: y)) } else { p.addLine(to: CGPoint(x: x, y: y)) }
                    }
                }.stroke(colour, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            }.frame(height: 22)
        case .strip(let blocks):
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4).fill(track)
                    ForEach(Array(blocks.enumerated()), id: \.offset) { _, b in
                        RoundedRectangle(cornerRadius: 3).fill(colour)
                            .frame(width: max(4, g.size.width * (b.upperBound - b.lowerBound)))
                            .offset(x: g.size.width * b.lowerBound)
                    }
                }
            }.frame(height: 11)
        }
    }
}

/// A tile on the Board: full colour, name on top, big figure, one line, the small picture at the bottom.
/// Without figures it shows the app's symbol large and the word "Open".
struct BoardTile: View {
    var entry: TileEntry
    var reading: TileReading
    var size: TileSize = .small
    /// 0.6: no figures because a permission is missing — the tile says "Allow in Settings" instead of "Open".
    var needsPermission = false
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                if AppIconView.has(entry.app) { AppIconView(app: entry.app, symbol: entry.symbol, colour: entry.colour, size: 18) }
                else { Image(systemName: entry.symbol).font(.caption.weight(.bold)) }
                Text(entry.name).font(.caption.weight(.bold)).lineLimit(1).minimumScaleFactor(0.8)
                if reading.needsYou, size != .small {
                    Spacer(minLength: 2)
                    Text("Needs you").font(.caption2.weight(.heavy)).foregroundStyle(.white).lineLimit(1).fixedSize()
                        .padding(.horizontal, 5).padding(.vertical, 1).background(.black.opacity(0.35), in: Capsule())
                        .overlay(Capsule().strokeBorder(.white, lineWidth: 1))
                        .accessibilityIdentifier("tile-needs-\(entry.key)")
                }
                if reading.demo {
                    Spacer(minLength: 2)
                    Text("Demo").font(.caption2.weight(.heavy)).foregroundStyle(entry.colour)
                        .padding(.horizontal, 5).padding(.vertical, 1).background(.white, in: Capsule())
                        .accessibilityIdentifier("tile-demo-\(entry.key)")
                }
            }
            if reading.hasFigures {
                Text(reading.figure).font(size == .large ? .largeTitle.weight(.heavy) : .title3.weight(.heavy)).lineLimit(1).minimumScaleFactor(0.6)
                Text(reading.line).font(size == .small ? .caption2 : .footnote).lineLimit(reading.change.isEmpty ? 2 : 1).opacity(0.95)
                if !reading.change.isEmpty, let t = reading.trend {
                    // 0.6: the change since yesterday — an arrow and the words.
                    HStack(spacing: 2) {
                        Image(systemName: t.symbol).font(.caption2.weight(.heavy))
                        Text(reading.change).font(.caption2.weight(.bold)).lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .accessibilityIdentifier("tile-change-\(entry.key)")
                }
                Spacer(minLength: 2)
                if reading.week.count > 1 {
                    // The 7-day line (0.2 on wide and large tiles; 0.4 on every tile — on a small one it takes the
                    // place of the small picture).
                    HStack(alignment: .bottom, spacing: 6) {
                        TileGraphicView(graphic: .spark(reading.week), colour: .white, track: .clear).frame(maxWidth: .infinity)
                        Text("7 days").font(.caption2.weight(.semibold)).opacity(0.9)
                    }
                    .accessibilityIdentifier("tile-week-\(entry.key)")
                }
                // The small picture, unless the 7-day line already stands there (small tile) or it is a line itself.
                if reading.needsYou, size == .small {
                    // On a small tile the name keeps its room: "Needs you" takes the place of the small picture.
                    Text("Needs you").font(.caption2.weight(.heavy)).foregroundStyle(.white).lineLimit(1)
                        .padding(.horizontal, 6).padding(.vertical, 1).background(.black.opacity(0.35), in: Capsule())
                        .overlay(Capsule().strokeBorder(.white, lineWidth: 1))
                } else if reading.week.count < 2 || (size != .small && !reading.graphic.isSpark) {
                    TileGraphicView(graphic: reading.graphic, colour: .white, track: .white.opacity(0.32))
                }
            } else {
                Spacer(minLength: 0)
                Group {
                    if AppIconView.has(entry.app) { AppIconView(app: entry.app, symbol: entry.symbol, colour: entry.colour, size: 44) }
                    else { Image(systemName: entry.symbol).font(.system(size: 34, weight: .semibold)) }
                }.frame(maxWidth: .infinity)
                Spacer(minLength: 0)
                Label(needsPermission ? "Allow in Settings" : "Open", systemImage: needsPermission ? "lock.fill" : "arrow.up.right")
                    .labelStyle(.titleOnly).font(.caption.weight(.bold)).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity)
            }
        }
        .foregroundStyle(.white)
        .padding(8)
        .frame(maxWidth: .infinity, minHeight: size == .large ? 170 : 112, maxHeight: size == .large ? 170 : 112, alignment: .topLeading)
        .background(entry.colour, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        // 0.6: a tile that needs him gets a white edge as well as its words.
        .overlay { if reading.needsYou { RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(.white, lineWidth: 3).padding(1).overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(entry.colour, lineWidth: 1.5)) } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(reading.hasFigures ? "\(entry.name): \(reading.needsYou ? "needs you, " : "")\(reading.figure), \(reading.line)\(reading.change.isEmpty ? "" : ", " + reading.change)" : (needsPermission ? "\(entry.name): allow it in Settings" : "\(entry.name): no figures yet, opens the app"))
    }
}

/// The tile inside a step card (white on the card's colour).
struct StepTilePanel: View {
    var reading: TileReading
    /// 0.4: the panel sits in the app's colour on the yellow or lilac card.
    var colour: Color = .clear
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(reading.figure).font(.title2.weight(.heavy))
            Text(reading.line).font(.subheadline)
            TileGraphicView(graphic: reading.graphic, colour: .white, track: .white.opacity(0.32))
        }
        .foregroundStyle(.white)
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(colour == .clear ? Color.white.opacity(0.18) : colour, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

extension TileGraphic {
    var isSpark: Bool { if case .spark = self { return true }; return false }
}


/// 0.6: the card a tap on a tile opens — the figure big, the change since yesterday, seven days, the details,
/// and a full-colour button to open the app.
struct TileDetail: View {
    var entry: TileEntry
    var reading: TileReading
    var open: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    BoardTile(entry: entry, reading: reading, size: .large)
                    if reading.week.count > 1 {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(reading.weekAhead ? "Next 7 days" : "Last 7 days").font(.caption.weight(.bold)).foregroundStyle(Theme.ink(entry.colour, scheme))
                            WeekBars(values: reading.week, colour: entry.colour, ahead: reading.weekAhead, lastDay: reading.weekStart ?? reading.updated ?? AppClock.now)
                        }
                        .padding(Theme.edge)
                        .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                        .accessibilityIdentifier("detail-week")
                    }
                    if !reading.details.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(Array(reading.details.enumerated()), id: \.offset) { _, d in
                                HStack(alignment: .firstTextBaseline, spacing: 6) {
                                    Circle().fill(entry.colour).frame(width: 6, height: 6)
                                    Text(d).font(.subheadline)
                                }
                            }
                        }
                        .padding(Theme.edge)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                        .accessibilityIdentifier("detail-lines")
                    }
                    if let u = reading.updated, !reading.demo {
                        Text("Figures from \(u.formatted(date: .abbreviated, time: .shortened))").font(.caption).foregroundStyle(.secondary)
                    }
                    Button(action: open) {
                        Label("Open \(AppCatalog.entry(entry.app)?.name ?? entry.name)", systemImage: "arrow.up.right.square.fill")
                            .font(.headline).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 46)
                            .background(entry.colour, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .accessibilityIdentifier("detail-open")
                }
                .padding(Theme.edge * 2)
            }
            .background(Theme.page(scheme))
            .navigationTitle(entry.name).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.fontWeight(.bold).accessibilityIdentifier("detail-done") } }
        }
        .presentationDetents([.medium, .large])
        .accessibilityIdentifier("tile-detail")
    }
}

/// Seven bars, oldest first, the last one (today) full colour; day letters underneath.
struct WeekBars: View {
    var values: [Double]
    var colour: Color
    /// The next seven days (first bar = the tile's day, `lastDay` = that first day) instead of the last seven (last bar = the day of the figures).
    var ahead = false
    var lastDay: Date = AppClock.now
    var body: some View {
        let hi = max(values.max() ?? 1, 0.0001)
        let cal = Calendar.current, anchor = cal.startOfDay(for: lastDay)
        let strong = ahead ? 0 : values.count - 1
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(Array(values.enumerated()), id: \.offset) { i, v in
                VStack(spacing: 2) {
                    RoundedRectangle(cornerRadius: 4).fill(colour.opacity(i == strong ? 1 : 0.45))
                        .frame(height: max(3, 54 * CGFloat(max(0, v) / hi)))
                    let d = cal.date(byAdding: .day, value: ahead ? i : i - (values.count - 1), to: anchor) ?? anchor
                    Text(d.formatted(.dateTime.weekday(.narrow))).font(.caption2).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity)
            }
        }.frame(height: 72, alignment: .bottom)
    }
}
