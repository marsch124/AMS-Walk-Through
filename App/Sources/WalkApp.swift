import SwiftUI
import WalkCore
import UserNotifications

@main
struct WalkApp: App {
    @StateObject private var store: Store
    @StateObject private var tiles: TileCenter
    @StateObject private var walk: Walk

    init() {
        UNUserNotificationCenter.current().delegate = ReminderTaps.shared
        ReminderCenter.registerActions()
        let s = Store(), t = TileCenter()
        _store = StateObject(wrappedValue: s)
        _tiles = StateObject(wrappedValue: t)
        _walk = StateObject(wrappedValue: Walk(store: s, tiles: t))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store).environmentObject(tiles).environmentObject(walk)
                .modifier(TestLook())
                // 0.6.7 (his order): every box he types in is seen, also when empty.
                .textFieldStyle(.seen)
        }
    }
}

/// `-look dark` / `-look light` force the look for pictures (simulators turn dark by themselves after sunset).
private struct TestLook: ViewModifier {
    private static let forced: ColorScheme? = {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-look"), i + 1 < a.count else { return nil }
        return a[i + 1] == "dark" ? .dark : a[i + 1] == "light" ? .light : nil
    }()
    func body(content: Content) -> some View { content.preferredColorScheme(TestLook.forced) }
}

/// Five tabs (0.4): Today (walk), Board (tiles), Plan (set it up), History, Settings. No gear any more.
struct RootView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var walk: Walk
    @Environment(\.scenePhase) private var phase
    @State private var tab = RootView.firstTab

    /// `-tab board|plan|history|settings` (or `-settings`) opens on that tab (pictures and screen tests).
    private static let firstTab: String = {
        let a = ProcessInfo.processInfo.arguments
        if a.contains("-settings") { return "settings" }
        guard let i = a.firstIndex(of: "-tab"), i + 1 < a.count else { return "today" }
        return a[i + 1]
    }()

    var body: some View {
        TabView(selection: $tab) {
            Tab("Today", systemImage: "figure.walk", value: "today") {
                TodayScreen(goToPlan: { tab = "plan" })
            }
            Tab("Board", systemImage: "square.grid.3x3.fill", value: "board") {
                BoardScreen(goToToday: { tab = "today" }, goToSettings: { tab = "settings" })
            }
            Tab("Plan", systemImage: "calendar.day.timeline.left", value: "plan") { PlanScreen() }
            Tab("History", systemImage: "circle.grid.3x3.fill", value: "history") { HistoryScreen() }
            Tab("Settings", systemImage: "gearshape.fill", value: "settings") { SettingsScreen(asTab: true) }
        }
        .tint(tab == "board" ? Theme.board : tab == "plan" ? Theme.plan : tab == "history" ? Theme.history : tab == "settings" ? Theme.settings : Theme.today)
        .onChange(of: phase) { _, new in
            if new == .active { walk.cameBack() } else if new == .background { walk.wentAway() }
        }
        // Any change to the plan, a list or a walk-through (also one arriving from the other device) renews the reminders.
        .onChange(of: store.data) { _, new in ReminderCenter.replan(new) }
        .onAppear {
            walk.cameBack()
            ReminderTaps.shared.onOpen = { tab = "today"; walk.startFromReminder() }
        }
        .onOpenURL { url in if let t = walk.handle(url) { tab = t } }
    }
}
