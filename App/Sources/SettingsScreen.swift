import SwiftUI
import WalkCore

/// Settings, shown in a sheet: reminders, what this iPhone may show on tiles, your data, About.
struct SettingsScreen: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var tiles: TileCenter
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss
    @State private var remindersOn = ReminderCenter.isOn
    @State private var remindersDenied = false
    @State private var copyNote = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.gap) {
                    reminders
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
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("settings-done")
                }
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
            note("This \(Device.name) only. The times are set per place in Plan.")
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
            allowRow(symbol: "bed.double.fill", colour: Color(hex: "4B3F8F"), title: "Sleep from Apple Health", done: tiles.healthAsked,
                     doneWord: "Asked", id: "settings-allow-health") { Task { await tiles.allowHealth() } }
            note("Apple does not tell apps whether you said yes; if the Sleep tile stays empty, allow it in the Health app.")
            allowRow(symbol: "cloud.sun.fill", colour: Color(hex: "4A9BE8"), title: "Weather", done: tiles.weatherAllowed,
                     doneWord: "Allowed", id: "settings-allow-weather") { tiles.allowWeather() }
            note("The weather comes from Open-Meteo. Only your rough place, within about 10 km, is sent.")
        }
    }

    private var otherTiles: some View {
        card("Tiles from other apps") {
            row("square.grid.2x2.fill", Color(hex: "8E4FD0"), "Tiles of your other apps show Open until those apps share their figures. PackTrack and CountDown are web apps: their figures cannot be read.") { EmptyView() }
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
