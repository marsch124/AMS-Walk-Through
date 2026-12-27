import SwiftUI
import WalkCore

/// Settings, the fifth tab (0.4; before, a sheet from a gear): reminders, calendar app, what this iPhone may show on tiles, your data, About.
struct SettingsScreen: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var tiles: TileCenter
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss
    @State private var remindersOn = ReminderCenter.isOn
    @Environment(\.scenePhase) private var phase
    @State private var remindersDenied = false
    @State private var copyNote = ""
    @State private var nudge = ReminderCenter.nudgeOn
    @AppStorage(CalendarChoice.key) private var fantastical = false
    /// Shown as a tab: no Done button (there is nothing to close).
    var asTab = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.gap) {
                    reminders
                    calendarApp
                    phoneTiles
                    otherTiles
                    yourData
                    about
                }
                .padding(Theme.edge)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .background(Theme.page(scheme))
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !asTab {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }.accessibilityIdentifier("settings-done")
                    }
                }
            }
        }
    }

    /// Which app a calendar step and the Calendar tile open (0.4, his wish: Fantastical).
    private var calendarApp: some View {
        card("Calendar app") {
            row("calendar.badge.clock", Color(hex: AppCatalog.entry("fantastical")?.hex ?? "B8323C"), "Calendar steps open",
                fantastical ? "Fantastical, on today" : "Apple Calendar") {
                Picker("Calendar steps open", selection: $fantastical) {
                    Text("Calendar").tag(false)
                    Text("Fantastical").tag(true)
                }
                .pickerStyle(.segmented).fixedSize().accessibilityIdentifier("settings-calendar-app")
            }
        }
    }

    // MARK: Building blocks

    private func card<C: View>(_ heading: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            PartHeading(text: heading, colour: Theme.settings)
            content()
        }
        .padding(Theme.edge)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.wash(Theme.settings, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }

    private func row<T: View>(_ symbol: String, _ colour: Color, _ title: String, _ sub: String? = nil,
                              @ViewBuilder trailing: () -> T) -> some View {
        HStack(spacing: 8) {
            IconBadge(symbol: symbol, colour: colour)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.body)
                if let sub { Text(sub).font(.footnote).foregroundStyle(.secondary) }
            }
            Spacer(minLength: 4)
            trailing()
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
    }

    private func allowRow(symbol: String, colour: Color, title: String, done: Bool, doneWord: String,
                          id: String, action: @escaping () -> Void) -> some View {
        row(symbol, colour, title) {
            if done {
                Label(doneWord, systemImage: "lock.open.fill").font(.subheadline)
                    .foregroundStyle(Theme.ink(Theme.done, scheme))
            } else {
                Button("Allow", action: action)
                    .buttonStyle(.borderedProminent).tint(colour).controlSize(.small)
                    .accessibilityIdentifier(id)
            }
        }
    }

    // MARK: Sections

    private var reminders: some View {
        let binding = Binding<Bool>(get: { remindersOn }, set: { setReminders($0) })
        return card("Reminders") {
            row("bell.badge.fill", Color(hex: "F0792A"), "Remind me at each walk-through's time") {
                Toggle("Reminders", isOn: binding).labelsHidden().tint(Color(hex: "F0792A"))
                    .accessibilityIdentifier("settings-reminders")
            }
            if remindersDenied {
                note("Notifications are switched off for Walk Through in the \(Device.name)'s Settings.")
                    .foregroundStyle(Theme.ink(Theme.warn, scheme))
            }
            row("bell.and.waves.left.and.right.fill", Color(hex: "D9506E"), "Second nudge after 20 min", "Only when the walk-through has not started") {
                Toggle("Second nudge", isOn: Binding(get: { nudge }, set: { v in
                    nudge = v; UserDefaults.standard.set(v, forKey: "reminders.nudge"); ReminderCenter.replan(store.data)
                })).labelsHidden().tint(Color(hex: "D9506E")).accessibilityIdentifier("settings-nudge")
            }
            note("This \(Device.name) only. The times are set per place in Plan. Mornings ring a rising chime, evenings a soft falling one. Press and hold a reminder for \"Later: 10, 30 or 60 min\". Tapping a reminder starts step 1.")
        }
        .task(id: phase) {   // also when he comes back from the system's Settings
            let refused = await ReminderCenter.refused()
            if remindersOn || !refused { remindersDenied = refused }
        }
    }

    private func setReminders(_ on: Bool) {
        Task {
            if on {
                let ok = await ReminderCenter.switchOn()
                remindersOn = ok; remindersDenied = !ok
            } else {
                ReminderCenter.switchOff()
                remindersOn = false; remindersDenied = false
            }
            ReminderCenter.replan(store.data)
        }
    }

    private var phoneTiles: some View {
        card("Tiles from this \(Device.name)") {
            allowRow(symbol: "calendar", colour: Color(hex: "E0453A"), title: "Calendar", done: tiles.calendarAllowed,
                     doneWord: "Allowed", id: "settings-allow-calendar") { Task { await tiles.allowCalendar() } }
            allowRow(symbol: "bed.double.fill", colour: Color(hex: "4B3F8F"), title: "Sleep and body from Apple Health", done: tiles.bodyAsked,
                     doneWord: "Asked", id: "settings-allow-health") { Task { await tiles.allowHealth() } }
            note("Sleep, Steps, Move and Heart tiles. Apple does not tell apps whether you said yes; if a tile stays empty, allow it in the Health app.")
            note("Daylight is worked out on this \(Device.name) from the rough place the weather uses; nothing more is sent.")
            allowRow(symbol: "cloud.sun.fill", colour: Color(hex: "4A9BE8"), title: "Weather", done: tiles.weatherAllowed,
                     doneWord: "Allowed", id: "settings-allow-weather") { tiles.allowWeather() }
            note("The weather comes from Open-Meteo. Only your rough place, within about 10 km, is sent.")
        }
    }

    private var otherTiles: some View {
        card("Tiles from other apps") {
            row("square.grid.2x2.fill", Color(hex: "8E4FD0"), "Tiles of your other apps show Open until those apps share their figures.") { EmptyView() }
            row("wand.and.stars", Color(hex: "C2378A"), "Example figures", "Tiles without figures show invented ones, marked Demo") {
                Toggle("Example figures", isOn: $tiles.examples).labelsHidden().tint(Color(hex: "C2378A")).accessibilityIdentifier("settings-examples")
            }
            NavigationLink { LinkTestScreen() } label: {
                row("link.badge.plus", Color(hex: "3F7FE0"), "Test all links", "Which of your apps open from here") { chevron }
            }
            .buttonStyle(.plain).accessibilityIdentifier("settings-links")
        }
    }

    private var cloudLine: String {
        if let n = store.storageNotice { return n }
        if !store.iCloudOn { return "On this \(Device.name) only \u{2014} iCloud is off" }
        guard let t = store.lastSynced else { return "Kept in iCloud" }
        let c = Calendar.current.dateComponents([.hour, .minute], from: t)
        return "Kept in iCloud \u{00B7} last checked " + Words.clock((c.hour ?? 0) * 60 + (c.minute ?? 0))
    }

    private var yourData: some View {
        card("Your data") {
            row(store.iCloudOn ? "icloud.fill" : "iphone", Color(hex: "3F7FE0"), cloudLine) { EmptyView() }
            NavigationLink { CopiesScreen() } label: {
                row("clock.arrow.circlepath", Color(hex: "5466C9"), "Safety copies", "\(store.safetyCopies.count) kept") {
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain).accessibilityIdentifier("settings-copies")
            Button { copyNote = store.writeCopy() ? "Copy made." : "The copy could not be made." } label: {
                Label("Make a copy now", systemImage: "doc.on.doc.fill")
            }
            .buttonStyle(MainButtonStyle(colour: Theme.settings))
            if !copyNote.isEmpty { note(copyNote) }
        }
    }

    private var versionLine: String {
        let info = Bundle.main.infoDictionary
        let v = info?["CFBundleShortVersionString"] as? String ?? "0.1"
        let b = info?["CFBundleVersion"] as? String ?? "1"
        return "Version \(v) (\(b))"
    }

    private var about: some View {
        card("About") {
            NavigationLink { GuideView() } label: {
                row("book.fill", Color(hex: "7A5AF8"), "How it works") { chevron }
            }
            .buttonStyle(.plain).accessibilityIdentifier("settings-guide")
            NavigationLink { WhatsNewView() } label: {
                row("sparkles", Color(hex: "E8604C"), "What's new") { chevron }
            }
            .buttonStyle(.plain).accessibilityIdentifier("settings-whatsnew")
            row("info.circle.fill", Color(hex: "6B5B95"), versionLine) { EmptyView() }
                .accessibilityElement(children: .combine).accessibilityIdentifier("settings-version")
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
    }
}

// MARK: - Safety copies

private struct CopiesScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var pending: URL?
    @State private var failed = false

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.gap) {
                if store.safetyCopies.isEmpty {
                    Text("No copies yet. Use \"Make a copy now\" in Settings.").font(.subheadline).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                ForEach(store.safetyCopies, id: \.self) { url in
                    CopyRow(url: url) { pending = url }
                }
                if failed {
                    Text("That copy could not be restored.").font(.footnote).foregroundStyle(Theme.ink(Theme.warn, scheme))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(Theme.edge)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.page(scheme))
        .navigationTitle("Safety copies")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Restore this copy?", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), presenting: pending) { url in
            Button("Restore", role: .destructive) {
                failed = !store.restore(from: url)
                ReminderCenter.replan(store.data)
            }
            Button("Cancel", role: .cancel) {}
        } message: { url in
            Text("Restore the copy of \(CopyRow.dateText(store.modified(url)))? Everything changed since then is replaced on all devices.")
        }
    }
}

private struct CopyRow: View {
    let url: URL
    var onRestore: () -> Void
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var summary = ""

    static func dateText(_ d: Date?) -> String {
        guard let d else { return "an unknown day" }
        let df = DateFormatter(); df.locale = Locale(identifier: "en_GB"); df.dateFormat = "d MMM yyyy"
        return df.string(from: d)
    }
    private var timeText: String {
        guard let d = store.modified(url) else { return "" }
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return " \u{00B7} " + Words.clock((c.hour ?? 0) * 60 + (c.minute ?? 0))
    }

    var body: some View {
        HStack(spacing: 8) {
            IconBadge(symbol: "clock.arrow.circlepath", colour: Color(hex: "5466C9"))
            VStack(alignment: .leading, spacing: 0) {
                Text(CopyRow.dateText(store.modified(url)) + timeText).font(.body)
                Text(summary).font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            Button("Restore", action: onRestore)
                .buttonStyle(.borderedProminent).tint(Theme.settings).controlSize(.small)
        }
        .padding(Theme.edge)
        .background(Theme.wash(Color(hex: "5466C9"), scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        .task(id: url) {
            if let d = store.peek(url) {
                summary = "\(d.liveSteps.count) steps \u{00B7} \(d.liveLists.count) lists \u{00B7} \(d.runs.filter { !$0.isRemoved }.count) walk-throughs"
            } else { summary = "Cannot be read" }
        }
    }
}


// MARK: - Test all links (0.2)

/// Every app a step can open: is it on this device (it answers to its address)? Nothing is opened unless "Open" is pressed.
private struct LinkTestScreen: View {
    @Environment(\.colorScheme) private var scheme
    @State private var found: [String: Bool] = [:]
    @State private var opened: [String: Bool] = [:]

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.gap) {
                Text("A green tick: the app is on this \(Device.name) and answers. A grey cross: not here, or no address yet. \"Open\" tries the page for real.")
                    .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                ForEach(AppCatalog.all) { a in
                    let ok = found[a.key]
                    HStack(spacing: 8) {
                        AppIconView(app: a.key, symbol: a.symbol, colour: a.colour)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(a.name).font(.body)
                            Text(a.links.first?.url ?? "no address yet").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        if let ok {
                            Label(ok ? "Opens" : a.links.first.flatMap { AppCatalog.fallback($0.url) } != nil ? "Web page" : "Not here", systemImage: ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .font(.footnote.weight(.bold)).foregroundStyle(ok ? Theme.done : Theme.skipped)
                        }
                        if let u = a.links.first.flatMap({ URL(string: $0.url) }) {
                            Button("Open") { LinkOpener.open(u) { r in Task { @MainActor in opened[a.key] = r; if AppCatalog.fallback(u.absoluteString) == nil { found[a.key] = r } } } }
                                .buttonStyle(.bordered).tint(a.colour).controlSize(.small)
                        }
                    }
                    .padding(6)
                    .background(Theme.wash(a.colour, scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .accessibilityIdentifier("links-row-\(a.key)")
                }
            }
            .padding(Theme.edge)
            .frame(maxWidth: 640).frame(maxWidth: .infinity)
        }
        .background(Theme.page(scheme))
        .navigationTitle("Test all links").navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: check)
    }

    /// Asks the system, app by app, whether something answers to the address (the addresses are listed in Info.plist).
    private func check() {
        for a in AppCatalog.all {
            guard let u = a.links.first.flatMap({ URL(string: $0.url) }) else { found[a.key] = false; continue }
            found[a.key] = UIApplication.shared.canOpenURL(u)
        }
    }
}
