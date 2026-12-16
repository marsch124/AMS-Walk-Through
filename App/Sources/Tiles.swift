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
        if demo { for t in TileCatalog.all { readings[t.key] = .sample(t.key, now: AppClock.now) }; updated = AppClock.now }
    }

    /// "Example figures" in Settings (0.2): tiles without figures show invented ones, marked "Demo".
    @Published var examples = UserDefaults.standard.bool(forKey: "tiles.examples") {
        didSet { UserDefaults.standard.set(examples, forKey: "tiles.examples") }
    }

    func reading(_ key: String) -> TileReading {
        let r = readings[key] ?? .empty
        if !r.hasFigures, examples, !demo { var x = TileReading.sample(key, now: AppClock.now); x.demo = true; x.nothingOpen = false; return x }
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
        try? await health.requestAuthorization(toShare: [], read: [HKCategoryType(.sleepAnalysis)])
        healthAsked = true; UserDefaults.standard.set(true, forKey: "tiles.healthAsked")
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
            }
            readings["sleep"] = r
        }
        if weatherAllowed {
            if place == nil { location.requestLocation() }
            if let p = place, let w = await weather(at: p, ahead: ahead, word: word, now: now) { readings["weather"] = w }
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
        let hours = (0..<24).filter { f.hourly.precipitation[i * 24 + $0] >= 0.2 }
        let snow = f.hourly.snowfall.count >= (i + 1) * 24 && hours.contains { f.hourly.snowfall[i * 24 + $0] > 0 }
        var r = TileMaker.weather(low: f.daily.temperature_2m_min[i], high: f.daily.temperature_2m_max[i], wetHours: hours, snow: snow, dayWord: word, now: now)
        // The 7-day line: the highest temperature of each of the seven days from the tile's day on.
        r.week = Array(f.daily.temperature_2m_max.dropFirst(i).prefix(7))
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
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                if AppIconView.has(entry.app) { AppIconView(app: entry.app, symbol: entry.symbol, colour: entry.colour, size: 18) }
                else { Image(systemName: entry.symbol).font(.caption.weight(.bold)) }
                Text(entry.name).font(.caption.weight(.bold)).lineLimit(1).minimumScaleFactor(0.8)
                if reading.demo {
                    Spacer(minLength: 2)
                    Text("Demo").font(.caption2.weight(.heavy)).foregroundStyle(entry.colour)
                        .padding(.horizontal, 5).padding(.vertical, 1).background(.white, in: Capsule())
                        .accessibilityIdentifier("tile-demo-\(entry.key)")
                }
            }
            if reading.hasFigures {
                Text(reading.figure).font(size == .large ? .largeTitle.weight(.heavy) : .title3.weight(.heavy)).lineLimit(1).minimumScaleFactor(0.6)
                Text(reading.line).font(size == .small ? .caption2 : .footnote).lineLimit(2).opacity(0.95)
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
                if reading.week.count < 2 || (size != .small && !reading.graphic.isSpark) {
                    TileGraphicView(graphic: reading.graphic, colour: .white, track: .white.opacity(0.32))
                }
            } else {
                Spacer(minLength: 0)
                Group {
                    if AppIconView.has(entry.app) { AppIconView(app: entry.app, symbol: entry.symbol, colour: entry.colour, size: 44) }
                    else { Image(systemName: entry.symbol).font(.system(size: 34, weight: .semibold)) }
                }.frame(maxWidth: .infinity)
                Spacer(minLength: 0)
                Text("Open").font(.caption.weight(.bold)).frame(maxWidth: .infinity)
            }
        }
        .foregroundStyle(.white)
        .padding(8)
        .frame(maxWidth: .infinity, minHeight: size == .large ? 170 : 112, maxHeight: size == .large ? 170 : 112, alignment: .topLeading)
        .background(entry.colour, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(reading.hasFigures ? "\(entry.name): \(reading.figure), \(reading.line)" : "\(entry.name): no figures yet, opens the app")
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
