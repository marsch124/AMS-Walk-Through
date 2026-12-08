import SwiftUI
import WalkCore
import UserNotifications

/// Runs the walk-through: starts it, opens the other app, and ticks the step when he comes back.
/// What is stored is the `RunRecord` in the store; only "which step is waiting in another app" is kept on this device.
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

    var now: (day: String, slot: Slot) { WeekClock.now(AppClock.now) }
    var plannedList: WalkList? { store.data.list(store.data.week.listID(now.slot)) }
    var record: RunRecord? { store.data.run(day: now.day, part: now.slot.part) }
    var run: Run? { record.map { Run(record: $0) } }

    // MARK: Starting and stepping

    func start(_ list: WalkList, short: Bool) {
        var run = Run.start(list: list, in: store.data, day: now.day, part: now.slot.part, short: short, now: .stamp)
        guard run.total > 0 else { problem = "\u{201C}\(list.name)\u{201D} has no steps yet. Add some in Plan."; return }
        selfTick(&run)
        justTicked = nil
        store.save(run: run.record)
        ReminderCenter.replan(store.data)
    }

    /// Takes today's walk-through of this slot away so another list (or the same one) can be started.
    func startOver() {
        guard var r = record else { return }
        r.meta.deletedAt = .stamp
        store.save(run: r)
        justTicked = nil
    }

    private func change(_ body: (inout Run) -> Void) {
        guard var run = run else { return }
        body(&run)
        selfTick(&run)
        store.save(run: run.record)
    }
    private func selfTick(_ run: inout Run) {
        run.selfTickWhileNothingOpen { id in
            guard let s = store.data.step(id), !s.tile.isEmpty else { return false }
            return tiles.reading(s.tile).nothingOpen
        }
    }

    func done(_ r: StepResult) { change { $0.tick(r.stepID) }; justTicked = r; clearWaiting() }
    func skip(_ r: StepResult) { change { $0.skip(r.stepID) }; justTicked = nil; clearWaiting() }
    func notDone(_ r: StepResult) {
        guard var run = run else { return }
        run.notDone(r.stepID)            // no self-tick here: he just said it is NOT done
        store.save(run: run.record)
        justTicked = nil
    }

    // MARK: Opening the other app and coming back

    func open(_ r: StepResult) {
        problem = nil
        guard let step = store.data.step(r.stepID), !step.link.isEmpty else { done(r); return }
        guard let url = URL(string: step.link) else { problem = "The address of \u{201C}\(step.title)\u{201D} cannot be read. Change it in Plan."; return }
        defaults.set(r.stepID, forKey: "waiting.step"); defaults.set(record?.id, forKey: "waiting.run"); defaults.set(Date(), forKey: "waiting.at")
        let name = step.appName.isEmpty ? step.title : step.appName
        UIApplication.shared.open(url, options: [:]) { [weak self] ok in
            Task { @MainActor in
                guard let self, !ok else { return }
                self.clearWaiting()
                self.problem = "\(name) did not open. Open it yourself, then come back and press Done."
            }
        }
    }
    private func clearWaiting() { for k in ["waiting.step", "waiting.run", "waiting.at"] { defaults.removeObject(forKey: k) } }

    /// The app is in front again: the step that was opened is ticked (when he was really away), tiles are read again.
    func cameBack() {
        if let id = defaults.string(forKey: "waiting.step"), let at = defaults.object(forKey: "waiting.at") as? Date,
           defaults.string(forKey: "waiting.run") == record?.id, let r = run?.record.results.first(where: { $0.stepID == id }) {
            if ReturnRule.ticks(openedAt: at, returnedAt: Date()) {
                if r.state == .open { done(r) } else { clearWaiting() }
            }
            // Sooner than that the other app has not really opened yet (the app is only passing through): keep waiting.
        } else { clearWaiting() }
        let part = now.slot.part
        Task {
            await tiles.refresh(part: part)
            if let run = self.run, !run.isFinished { self.change { _ in } }      // a tile may now say "nothing open"
            ReminderCenter.replan(self.store.data)
        }
    }

    /// Links other apps can call: amswalk://done (tick the waiting step), amswalk://start (begin this slot's walk-through).
    /// Returns the tab to show.
    func handle(_ url: URL) -> String? {
        guard url.scheme == "amswalk" else { return nil }
        switch url.host {
        case "done":
            if let id = defaults.string(forKey: "waiting.step"), let r = run?.record.results.first(where: { $0.stepID == id }), r.state == .open { done(r) }
            return "today"
        case "start":
            if record == nil, let list = plannedList { start(list, short: false) }
            return "today"
        case "board": return "board"
        default: return "today"
        }
    }
}

/// Plans the reminders: one notification per place at its time, for the coming week, renewed whenever the app is used.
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
