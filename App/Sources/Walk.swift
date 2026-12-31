import SwiftUI
import WalkCore
import UserNotifications

/// Runs the walk-through: starts it, opens the other app, and ticks the step when he comes back.
/// What is stored is the `RunRecord` in the store; only "which step is waiting in another app" and
/// "which steps he said are NOT done" are kept on this device.
@MainActor
final class Walk: ObservableObject {
    let store: Store
    let tiles: TileCenter
    /// The step that was just ticked — shown with "Not done" so the tick can be taken back.
    @Published var justTicked: StepResult?
    /// A plain sentence when something did not work ("PARAGON did not open …").
    @Published var problem: String?
    /// 0.5: once a day, apps in the week plan that no longer answer their link (e.g. deleted, or an update dropped it).
    @Published var linkWarning: String?
    /// The step just skipped — shown with one-tap reasons (0.2).
    @Published var justSkipped: StepResult?
    /// Counts up each time steps tick themselves on coming back: the hand feels a soft tap (0.2).
    @Published var autoTicks = 0
    private let defaults = UserDefaults.standard

    init(store: Store, tiles: TileCenter) { self.store = store; self.tiles = tiles }

    /// The slot on screen: the clock's slot, or the one before while its walk-through is still being walked.
    var now: (day: String, slot: Slot) { WeekClock.shown(AppClock.now, data: store.data) }
    /// The list planned now: Sunday's on a public holiday (when Plan says so), none on a day away.
    var plannedList: WalkList? { WeekClock.plannedList(day: now.day, part: now.slot.part, data: store.data) }
    var away: AwaySpan? { store.data.week.isAway(now.day) }
    /// About how many minutes are left in the walk-through under way.
    var minutesLeft: Int { run?.minutesLeft { store.data.step($0)?.minutes ?? 1 } ?? 0 }
    var record: RunRecord? { store.data.run(day: now.day, part: now.slot.part) }
    var run: Run? { record.map { Run(record: $0) } }

    // MARK: Starting and stepping

    func start(_ list: WalkList, short: Bool) {
        problem = nil; justTicked = nil; justSkipped = nil; clearWaiting(); keptOpen = []
        let slot = now
        var run = Run.start(list: list, in: store.data, day: slot.day, part: slot.slot.part, short: short, now: .stamp)
        guard run.total > 0 else {
            problem = store.data.steps(of: list).isEmpty ? "\u{201C}\(list.name)\u{201D} has no steps yet. Add some in Plan."
                : "No step of \u{201C}\(list.name)\u{201D} is due today (see How often on its steps)."
            return
        }
        selfTick(&run)
        store.save(run: run.record)
    }

    /// Takes today's walk-through of this slot away so another list (or the same one) can be started.
    func startOver() {
        guard var r = record else { return }
        r.meta.deletedAt = .stamp
        store.save(run: r)
        problem = nil; justTicked = nil; justSkipped = nil; clearWaiting(); keptOpen = []
    }

    /// Pause: the walk-through stays on offer for 12 hours, also after its time (0.2).
    func pause() { change { $0.setPaused(true) }; justTicked = nil; justSkipped = nil }
    func carryOn() { change { $0.setPaused(false) } }
    /// A step from the library for today only, right after the current one (0.2).
    func addForToday(_ step: Step) { problem = nil; change { $0.addForToday(step) } }
    /// The short note after Done (0.2).
    func setNote(_ r: StepResult, _ note: String) { change { $0.setNote(r.stepID, note.trimmingCharacters(in: .whitespacesAndNewlines)) } }
    /// One tap on a reason after Skip (0.2).
    func skipReason(_ r: StepResult, _ reason: String) { change { $0.skip(r.stepID, reason: reason) }; justSkipped = nil }

    /// Applies a change and saves ONLY when something really changed: a save stamps the record, and a stamp
    /// without a change would let this device win over a tick made on the other one.
    private func change(_ body: (inout Run) -> Void) {
        guard var run = run else { return }
        let before = run.record
        body(&run)
        selfTick(&run)
        if run.record != before { store.save(run: run.record) }
    }
    private func selfTick(_ run: inout Run) {
        let kept = keptOpen
        let ticked = run.selfTickWhileNothingOpen { id in
            guard !kept.contains(id), let s = store.data.step(id), !s.tile.isEmpty else { return false }
            return tiles.reading(s.tile).nothingOpen
        }
        if !ticked.isEmpty { autoTicks += 1 }
    }

    /// Skip with the answer to "Why skip?" (0.4: asked before the skip, as a clear question).
    func skip(_ r: StepResult, reason: String) { problem = nil; clearWaiting(); change { $0.skip(r.stepID, reason: reason) }; justTicked = nil; justSkipped = nil }
    /// "Skip the whole walk-through" (0.4): every step left is skipped with the one reason.
    func skipRest(reason: String) { problem = nil; clearWaiting(); change { $0.skipRest(reason: reason) }; justTicked = nil; justSkipped = nil }
    /// Back (0.4): the step before is up again, its Done or Skip taken back; it is not ticked by itself again.
    func back() {
        problem = nil; clearWaiting()
        guard var run = run, let id = run.back() else { return }
        keptOpen.insert(id)
        store.save(run: run.record)
        justTicked = nil; justSkipped = nil
    }

    func done(_ r: StepResult) { problem = nil; clearWaiting(); change { $0.tick(r.stepID) }; justTicked = r; justSkipped = nil }
    func skip(_ r: StepResult) { problem = nil; clearWaiting(); change { $0.skip(r.stepID) }; justTicked = nil; justSkipped = r }
    /// "Not done": the step is up again and stays up — it is not ticked by itself a second time.
    func notDone(_ r: StepResult) {
        problem = nil; clearWaiting()
        keptOpen.insert(r.stepID)
        guard var run = run else { return }
        run.notDone(r.stepID)
        store.save(run: run.record)
        justTicked = nil
    }

    /// Steps he took back with "Not done" in this walk-through (this device only).
    private var keptOpen: Set<String> {
        get { defaults.string(forKey: "keptOpen.run") == record?.id ? Set(defaults.stringArray(forKey: "keptOpen.steps") ?? []) : [] }
        set { defaults.set(record?.id, forKey: "keptOpen.run"); defaults.set(Array(newValue), forKey: "keptOpen.steps") }
    }

    // MARK: Opening the other app and coming back

    func open(_ r: StepResult) {
        problem = nil
        guard let step = store.data.step(r.stepID), !step.link.isEmpty else { done(r); return }
        let address = AppCatalog.stepLink(step.link, fantastical: CalendarChoice.fantastical, part: now.slot.part)
        guard let url = URL(string: address) else { problem = "The address of \u{201C}\(step.title)\u{201D} cannot be read. Change it in Plan."; return }
        defaults.set(r.stepID, forKey: "waiting.step"); defaults.set(record?.id, forKey: "waiting.run")
        defaults.set(Date(), forKey: "waiting.at"); defaults.set(false, forKey: "waiting.left")
        let name = address.hasPrefix("x-fantastical") && !step.link.hasPrefix("x-fantastical") ? "Fantastical" : (step.appName.isEmpty ? step.title : step.appName)
        LinkOpener.open(url, toTestFlight: { [weak self] in
            // Only its page in TestFlight opens (0.6.5): coming back proves nothing, so this step never ticks itself.
            self?.clearWaiting()
            self?.problem = "\(name) opens through TestFlight: tap Open there. Press Done here when you have finished."
        }) { [weak self] ok in
            Task { @MainActor in
                guard let self, !ok else { return }
                self.clearWaiting()
                self.problem = "\(name) did not open. Open it yourself, then come back and press Done."
            }
        }
    }
    private func clearWaiting() { for k in ["waiting.step", "waiting.run", "waiting.at", "waiting.left"] { defaults.removeObject(forKey: k) } }

    /// 0.5: asks the system once a day whether every app the plan opens still answers its link.
    private func checkLinks() {
        let today = Calendar.current.startOfDay(for: Date())
        if let last = defaults.object(forKey: "links.checkedDay") as? Date, last == today, linkWarning == nil { return }
        defaults.set(today, forKey: "links.checkedDay")
        let silent = AppCatalog.appsInPlan(store.data).filter { a in
            guard let u = a.links.first.flatMap({ URL(string: $0.url) }) else { return false }
            return !LinkOpener.canOpen(u)
        }
        linkWarning = AppCatalog.linkWarning(silent)
    }

    /// This app left the screen: if a step was just opened, he really went to the other app.
    func wentAway() { if defaults.string(forKey: "waiting.step") != nil { defaults.set(true, forKey: "waiting.left") } }

    /// The app is in front again. The opened step is ticked when he was really away (this app left the screen, for
    /// at least 3 seconds and at most 3 hours). Either way the waiting ends here, so nothing old can tick later.
    func cameBack() {
        checkLinks()
        if let id = defaults.string(forKey: "waiting.step"), let at = defaults.object(forKey: "waiting.at") as? Date {
            let sameRun = defaults.string(forKey: "waiting.run") == record?.id
            let away = ReturnRule.ticks(openedAt: at, returnedAt: Date(), wentAway: defaults.bool(forKey: "waiting.left"))
            let step = run?.record.results.first { $0.stepID == id }
            clearWaiting()
            if sameRun, away, let step, step.state == .open { done(step); autoTicks += 1 }
        }
        let part = now.slot.part, day = now.day
        Task {
            await tiles.refresh(part: part, day: day)
            self.change { _ in }                 // a tile may now say "nothing open"; saved only if something changed
        }
    }

    /// A tap on the reminder: straight to step 1 of the planned walk-through (or back to the one under way) (0.2).
    func startFromReminder() {
        if let r = record { if r.paused { carryOn() }; return }
        if let list = plannedList { start(list, short: false) }
    }

    /// Links other apps can call: amswalk://done (tick the waiting step), amswalk://start (begin this slot's walk-through).
    /// Returns the tab to show.
    func handle(_ url: URL) -> String? {
        guard url.scheme == "amswalk" else { return nil }
        switch url.host {
        case "done":
            if let id = defaults.string(forKey: "waiting.step"), defaults.string(forKey: "waiting.run") == record?.id,
               let r = run?.record.results.first(where: { $0.stepID == id }), r.state == .open { done(r) }
            clearWaiting()
            return "today"
        case "start":
            startFromReminder()
            return "today"
        case "board": return "board"
        default: return "today"
        }
    }
}

/// Plans the reminders: one notification per place at its time, for the coming week, renewed whenever the
/// plan, a list or a walk-through changes.
@MainActor
enum ReminderCenter {
    static var isOn: Bool { UserDefaults.standard.bool(forKey: "reminders.on") }

    /// The second nudge 20 minutes later (0.2): on unless switched off in Settings.
    static var nudgeOn: Bool { UserDefaults.standard.object(forKey: "reminders.nudge") as? Bool ?? true }
    static let category = "walk.reminder"

    /// "Later" on the reminder itself: 10, 30 or 60 minutes (0.2).
    static func registerActions() {
        let later = [10, 30, 60].map { UNNotificationAction(identifier: "later.\($0)", title: "Later: \($0) min", options: []) }
        UNUserNotificationCenter.current().setNotificationCategories([UNNotificationCategory(identifier: category, actions: later, intentIdentifiers: [], options: [])])
    }
    static func sound(_ slotKey: String) -> UNNotificationSound {
        UNNotificationSound(named: UNNotificationSoundName(slotKey.hasSuffix("m") ? "walk-morning.caf" : "walk-evening.caf"))
    }

    /// 🚨 Never on the screen's thread: taking a planned reminder away WAITS for the system's notification service, and the app
    /// stands still for as long as that is slow (seen in AMS Stop Complaining, 26 Dec 2026). One at a time, in order.
    private static let line = DispatchQueue(label: "com.schabbauer.AMSWalkThrough.reminders", qos: .utility)
    private static func offScreen(_ work: @escaping () -> Void) async {
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in line.async { work(); c.resume() } }
    }
    /// Counts the plans: an older one that is still running stops when a newer one begins.
    private static var round = 0

    static func replan(_ data: WalkData) {
        guard !Store.isDemo, !Store.isUITesting else { return }
        round += 1
        let mine = round
        let planned = isOn ? Reminders.plan(data, from: Date(), days: 7, nudge: nudgeOn) : []
        Task { @MainActor in
            await offScreen {}   // a removal asked for earlier (switched off) is through first
            let center = UNUserNotificationCenter.current()
            let old = await center.pendingNotificationRequests().map(\.identifier)
            guard mine == round else { return }
            // "Later" reminders he asked for himself stay ("later." ids) unless that walk-through has started.
            let started = Set(data.runs.filter { !$0.isRemoved }.map(\.id))
            // Only what is no longer planned goes; the rest is replaced one by one (same id), so an app stopped halfway still has them.
            let wanted = Set(planned.map(\.id))
            let gone = old.filter {
                ($0.hasPrefix("walk.") && !wanted.contains($0)) || ($0.hasPrefix("later.") && started.contains(String($0.dropFirst(6).prefix(12))))
            }
            if !gone.isEmpty { await offScreen { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: gone) } }
            for p in planned {
                guard mine == round else { return }
                let content = UNMutableNotificationContent()
                content.title = p.title; content.body = p.body; content.sound = sound(p.slotKey)
                content.categoryIdentifier = category
                content.userInfo = ["day": p.day, "slot": p.slotKey]
                let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: p.date)
                try? await center.add(UNNotificationRequest(identifier: p.id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
            }
        }
    }

    /// Asks once for permission and switches the reminders on. Returns false when he said no.
    static func switchOn() async -> Bool {
        let ok = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        UserDefaults.standard.set(ok, forKey: "reminders.on")
        return ok
    }
    /// "Later: 10 min" pressed on a reminder: the same reminder again after that many minutes.
    static func later(_ minutes: Int, from content: UNNotificationContent) async {
        let c = (content.mutableCopy() as? UNMutableNotificationContent) ?? UNMutableNotificationContent()
        let day = (content.userInfo["day"] as? String) ?? "", slot = (content.userInfo["slot"] as? String) ?? "e"
        let id = "later." + day + "-" + String(slot.suffix(1)) + ".\(Int(Date().timeIntervalSince1970))"
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: c,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(minutes * 60), repeats: false)))
    }
    static func switchOff() {
        UserDefaults.standard.set(false, forKey: "reminders.on")
        round += 1
        line.async { UNUserNotificationCenter.current().removeAllPendingNotificationRequests() }
    }
    /// Notifications are switched off for the app in the system's Settings: nothing would ring.
    static func refused() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }
}


/// Taps on a reminder (0.2): the reminder itself starts step 1; "Later" plans it again.
final class ReminderTaps: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ReminderTaps()
    /// Set by the app once it is up; a tap that came before waits here.
    @MainActor var onOpen: (() -> Void)? { didSet { if waiting, let onOpen { waiting = false; onOpen() } } }
    @MainActor private var waiting = false
    /// 🚨 Keep the form WITH a completion handler: the `async` form tells iOS "handled" from a background thread, and
    /// UIKit stops the app for that (crash on a tap on a reminder, AMS Stop Complaining, 26 Dec 2026). Here: main thread.
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        Task { @MainActor in
            await self.take(response)
            completionHandler()
        }
    }
    private func take(_ response: UNNotificationResponse) async {
        let id = response.actionIdentifier
        if id.hasPrefix("later."), let m = Int(id.dropFirst(6)) {
            await ReminderCenter.later(m, from: response.notification.request.content)
            return
        }
        guard id == UNNotificationDefaultActionIdentifier else { return }
        await MainActor.run { if let f = onOpen { f() } else { waiting = true } }
    }
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        DispatchQueue.main.async { completionHandler([.banner, .sound]) }
    }
}

/// "Calendar steps open: Calendar / Fantastical" (0.4, Settings). Kept on this device.
enum CalendarChoice {
    static let key = "calendar.fantastical"
    static var fantastical: Bool { UserDefaults.standard.bool(forKey: key) }
}

/// Opens an app's address; when nothing answers, the page that stands in for it, if there is one (0.6.4: CountDown; 0.6.5: TestFlight for new apps).
@MainActor
enum LinkOpener {
    static func open(_ url: URL, toTestFlight: (@MainActor () -> Void)? = nil, done: @escaping @MainActor (Bool) -> Void) {
        UIApplication.shared.open(url, options: [:]) { ok in
            Task { @MainActor in
                guard !ok, let page = AppCatalog.fallback(url.absoluteString).flatMap({ URL(string: $0) }) else { done(ok); return }
                if AppCatalog.standIn(url.absoluteString) == "TestFlight" { toTestFlight?() }
                UIApplication.shared.open(page, options: [:]) { ok in Task { @MainActor in done(ok) } }
            }
        }
    }
    static func canOpen(_ url: URL) -> Bool {
        UIApplication.shared.canOpenURL(url) || AppCatalog.fallback(url.absoluteString) != nil
    }
}
