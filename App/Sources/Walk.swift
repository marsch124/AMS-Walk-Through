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
    private let defaults = UserDefaults.standard

    init(store: Store, tiles: TileCenter) { self.store = store; self.tiles = tiles }

    /// The slot on screen: the clock's slot, or the one before while its walk-through is still being walked.
    var now: (day: String, slot: Slot) { WeekClock.shown(AppClock.now, data: store.data) }
    var plannedList: WalkList? { store.data.list(store.data.week.listID(now.slot)) }
    var record: RunRecord? { store.data.run(day: now.day, part: now.slot.part) }
    var run: Run? { record.map { Run(record: $0) } }

    // MARK: Starting and stepping

    func start(_ list: WalkList, short: Bool) {
        problem = nil; justTicked = nil; clearWaiting(); keptOpen = []
        let slot = now
        var run = Run.start(list: list, in: store.data, day: slot.day, part: slot.slot.part, short: short, now: .stamp)
        guard run.total > 0 else { problem = "\u{201C}\(list.name)\u{201D} has no steps yet. Add some in Plan."; return }
        selfTick(&run)
        store.save(run: run.record)
    }

    /// Takes today's walk-through of this slot away so another list (or the same one) can be started.
    func startOver() {
        guard var r = record else { return }
        r.meta.deletedAt = .stamp
        store.save(run: r)
        problem = nil; justTicked = nil; clearWaiting(); keptOpen = []
    }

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
        run.selfTickWhileNothingOpen { id in
            guard !kept.contains(id), let s = store.data.step(id), !s.tile.isEmpty else { return false }
            return tiles.reading(s.tile).nothingOpen
        }
    }

    func done(_ r: StepResult) { problem = nil; clearWaiting(); change { $0.tick(r.stepID) }; justTicked = r }
    func skip(_ r: StepResult) { problem = nil; clearWaiting(); change { $0.skip(r.stepID) }; justTicked = nil }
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
        guard let url = URL(string: step.link) else { problem = "The address of \u{201C}\(step.title)\u{201D} cannot be read. Change it in Plan."; return }
        defaults.set(r.stepID, forKey: "waiting.step"); defaults.set(record?.id, forKey: "waiting.run")
        defaults.set(Date(), forKey: "waiting.at"); defaults.set(false, forKey: "waiting.left")
        let name = step.appName.isEmpty ? step.title : step.appName
        UIApplication.shared.open(url, options: [:]) { [weak self] ok in
            Task { @MainActor in
                guard let self, !ok else { return }
                self.clearWaiting()
                self.problem = "\(name) did not open. Open it yourself, then come back and press Done."
            }
        }
    }
    private func clearWaiting() { for k in ["waiting.step", "waiting.run", "waiting.at", "waiting.left"] { defaults.removeObject(forKey: k) } }

    /// This app left the screen: if a step was just opened, he really went to the other app.
    func wentAway() { if defaults.string(forKey: "waiting.step") != nil { defaults.set(true, forKey: "waiting.left") } }

    /// The app is in front again. The opened step is ticked when he was really away (this app left the screen, for
    /// at least 3 seconds and at most 3 hours). Either way the waiting ends here, so nothing old can tick later.
    func cameBack() {
        if let id = defaults.string(forKey: "waiting.step"), let at = defaults.object(forKey: "waiting.at") as? Date {
            let sameRun = defaults.string(forKey: "waiting.run") == record?.id
            let away = ReturnRule.ticks(openedAt: at, returnedAt: Date(), wentAway: defaults.bool(forKey: "waiting.left"))
            let step = run?.record.results.first { $0.stepID == id }
            clearWaiting()
            if sameRun, away, let step, step.state == .open { done(step) }
        }
        let part = now.slot.part, day = now.day
        Task {
            await tiles.refresh(part: part, day: day)
            self.change { _ in }                 // a tile may now say "nothing open"; saved only if something changed
        }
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
            if record == nil, let list = plannedList { start(list, short: false) }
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

    static func replan(_ data: WalkData) {
        guard !Store.isDemo, !Store.isUITesting else { return }
        let center = UNUserNotificationCenter.current()
        let planned = isOn ? Reminders.plan(data, from: Date(), days: 7) : []
        center.getPendingNotificationRequests { old in
            center.removePendingNotificationRequests(withIdentifiers: old.map(\.identifier).filter { $0.hasPrefix("walk.") })
            for p in planned {
                let content = UNMutableNotificationContent()
                content.title = p.title; content.body = p.body; content.sound = .default
                let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: p.date)
                center.add(UNNotificationRequest(identifier: p.id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
            }
        }
    }

    /// Asks once for permission and switches the reminders on. Returns false when he said no.
    static func switchOn() async -> Bool {
        let ok = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        UserDefaults.standard.set(ok, forKey: "reminders.on")
        return ok
    }
    static func switchOff() {
        UserDefaults.standard.set(false, forKey: "reminders.on")
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }
}
