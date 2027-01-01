import SwiftUI
import WalkCore

// The 14 places of the week (7 days x morning, evening) and the sheet that sets one place.

/// A stable colour for a list, from a fixed palette of 8 strong colours (no teal, no grey).
enum ListPalette {
    static let hexes = ["E8604C", "7A5AF8", "E58A2E", "2E9E5B", "D9506E", "3F7FE0", "C2378A", "A0673A"]
    static func hex(_ id: String) -> String {
        var h: UInt32 = 5381
        for b in id.utf8 { h = (h &* 33) &+ UInt32(b) }
        return hexes[Int(h % UInt32(hexes.count))]
    }
    static func colour(_ id: String) -> Color { Color(hex: hex(id)) }
}

/// A card washed in a colour, 8 pt inside.
struct PlanCard: ViewModifier {
    var colour: Color
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        content.padding(Theme.edge)
            .background(Theme.wash(colour, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }
}
extension View {
    func planCard(_ colour: Color = Theme.plan) -> some View { modifier(PlanCard(colour: colour)) }
}

struct WeekGridView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    var selectedListID: String? = nil
    var onOpenList: (String) -> Void = { _ in }
    @State private var editing: Slot?
    private struct DayPick: Identifiable { let id: Int }
    @State private var copying: DayPick?

    var body: some View {
        VStack(spacing: 4) {
            ForEach(1...7, id: \.self) { day in
                HStack(spacing: 4) {
                    // Tap the day's name: copy its plan to other days (0.2).
                    Button { copying = DayPick(id: day) } label: {
                        Text(Slot.dayShort[day - 1])
                            .font(.footnote.weight(.bold)).underline()
                            .foregroundStyle(Theme.ink(Theme.plan, scheme))
                            .frame(width: 32, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Copy \(Slot.dayNames[day - 1]) to other days")
                    .accessibilityIdentifier("week-day-\(day)")
                    cell(Slot(day, .morning))
                    cell(Slot(day, .evening))
                }
            }
        }
        .sheet(item: $editing) { slot in
            PlaceSheet(slot: slot, onOpenList: onOpenList)
        }
        .sheet(item: $copying) { d in CopyDaySheet(from: d.id) }
    }

    @ViewBuilder
    private func cell(_ slot: Slot) -> some View {
        let list = store.data.list(store.data.week.listID(slot))
        Button { editing = slot } label: {
            if let list {
                filled(slot, list)
            } else {
                empty(slot)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(list.map { "\(slot.name), \($0.name)" } ?? "\(slot.name), empty")
        .accessibilityIdentifier("week-cell-\(slot.key)")
    }

    /// 0.4: morning places are yellow, evening places lilac (his wish), whatever the list.
    private func filled(_ slot: Slot, _ list: WalkList) -> some View {
        let c = Theme.strong(slot.part)
        let picked = list.id == selectedListID
        let reminds = store.data.week.reminds(slot)
        return HStack(spacing: 4) {
            Image(systemName: slot.part.symbol).font(.caption).foregroundStyle(Theme.onFill(slot.part, scheme))
            VStack(alignment: .leading, spacing: 0) {
                Text(list.name.isEmpty ? "Untitled list" : list.name)
                    .font(.caption.weight(.semibold)).foregroundStyle(Theme.onFill(slot.part, scheme))
                    .lineLimit(2).minimumScaleFactor(0.85).multilineTextAlignment(.leading)
                if reminds {
                    Text(Words.clock(store.data.week.time(slot))).font(.caption2).foregroundStyle(Theme.onFill(slot.part, scheme).opacity(0.8))
                } else {
                    Image(systemName: "bell.slash.fill").font(.caption2).foregroundStyle(Theme.onFill(slot.part, scheme).opacity(0.8))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6).padding(.vertical, 2)
        .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
        .background(Theme.fill(slot.part, scheme), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(c.opacity(picked ? 1 : 0.5), lineWidth: picked ? 2.5 : 1))
    }

    private func empty(_ slot: Slot) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "plus").font(.footnote.weight(.bold))
            Text("Add").font(.caption.weight(.semibold))
        }
        .foregroundStyle(Theme.ink(Theme.strong(slot.part), scheme))
        .frame(maxWidth: .infinity, minHeight: 40)
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(Theme.strong(slot.part).opacity(0.8), style: StrokeStyle(lineWidth: 1.2, dash: [4, 3])))
    }
}

// MARK: - The sheet for one place

struct PlaceSheet: View {
    let slot: Slot
    var onOpenList: (String) -> Void
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var typed = ""
    @State private var listID: String?
    @State private var time = Date()
    @State private var remind = true
    @State private var loaded = false

    private var lists: [WalkList] {
        store.data.liveLists.sorted {
            if ($0.part == slot.part) != ($1.part == slot.part) { return $0.part == slot.part }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    private var found: [WalkList] {
        let all = lists
        // Only while the search field is shown: a word typed earlier must not hide lists once the field is gone.
        guard all.count > 10 else { return all }
        return PickSearch.hits(typed, in: all.map { PickItem(id: $0.id, name: $0.name) }).compactMap { hit in all.first { $0.id == hit.id } }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.gap) {
                    PartHeading(text: "Which list", colour: Theme.plan)
                    if lists.count > 10 { GridSearch(text: $typed, prompt: "Search lists", id: "place-search") }
                    ForEach(found) { l in listRow(l) }
                    if found.isEmpty, !lists.isEmpty {
                        Text("No list has \u{201C}\(typed)\u{201D} in its name.").font(.footnote).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    noneRow
                    Button { makeOwnList() } label: { Label("New list for this place only", systemImage: "plus") }
                        .buttonStyle(MainButtonStyle(colour: Theme.plan))
                        .accessibilityIdentifier("place-new-list")
                    if listID != nil {
                        PartHeading(text: "Reminder", colour: Theme.plan)
                        VStack(spacing: Theme.gap) {
                            HStack(spacing: 8) {
                                IconBadge(symbol: "clock.fill", colour: Theme.board)
                                DatePicker("Reminder time", selection: $time, in: Self.range(for: slot.part), displayedComponents: .hourAndMinute)
                            }
                            HStack(spacing: 8) {
                                IconBadge(symbol: "bell.fill", colour: Theme.history)
                                Toggle("Remind me", isOn: $remind).tint(Theme.plan)
                            }
                        }
                        .planCard()
                        Text("Morning walk-throughs are on offer until 15:00, evening ones from 15:00.")
                            .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(Theme.edge)
            }
            .background(Theme.page(scheme).ignoresSafeArea())
            .navigationTitle(slot.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("place-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { commit(listID); dismiss() }
                        .fontWeight(.semibold)
                        .accessibilityIdentifier("place-save")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .accessibilityIdentifier("place-sheet")
        .onAppear(perform: load)
    }

    private func listRow(_ l: WalkList) -> some View {
        let c = ListPalette.colour(l.id)
        let n = store.data.steps(of: l).count
        return Button { listID = l.id } label: {
            HStack(spacing: 8) {
                IconBadge(symbol: l.part.symbol, colour: c)
                VStack(alignment: .leading, spacing: 0) {
                    Text(l.name.isEmpty ? "Untitled list" : l.name).font(.subheadline.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
                    Text("\(Words.steps(n)) · about \(store.data.minutes(of: l)) min").font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 4)
                if listID == l.id { Image(systemName: "checkmark").font(.headline).foregroundStyle(Theme.ink(Theme.plan, scheme)) }
            }
            .padding(6)
            .background(Theme.wash(c, scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("place-list-\(l.id)")
    }

    private var noneRow: some View {
        Button { listID = nil } label: {
            HStack(spacing: 8) {
                IconBadge(symbol: "slash.circle.fill", colour: Theme.settings)
                Text("No walk-through").font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                Spacer(minLength: 4)
                if listID == nil { Image(systemName: "checkmark").font(.headline).foregroundStyle(Theme.ink(Theme.plan, scheme)) }
            }
            .padding(6)
            .background(Theme.wash(Theme.settings, scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("place-none")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        let w = store.data.week
        listID = store.data.list(w.listID(slot)) != nil ? w.listID(slot) : nil
        time = Self.date(from: Self.clamped(w.time(slot), slot.part))
        remind = !w.quiet.contains(slot.key)
    }

    private func makeOwnList() {
        let l = WalkList(name: slot.name, part: slot.part)
        store.save(list: l)
        commit(l.id)
        dismiss()
        onOpenList(l.id)
    }

    private func commit(_ id: String?) {
        let key = slot.key
        let m = Self.clamped(Self.minutes(from: time), slot.part)
        let rem = remind
        store.setWeek { w in
            w.quiet.removeAll { $0 == key }
            if let id {
                w.lists[key] = id
                w.times[key] = m
                if !rem { w.quiet.append(key) }
            } else {
                w.lists[key] = nil
                w.times[key] = nil
            }
        }
        ReminderCenter.replan(store.data)
    }

    /// Morning 03:00 to 14:59, evening 15:00 to 23:59.
    static func limits(_ part: PartOfDay) -> ClosedRange<Int> { part == .morning ? 180...899 : 900...1439 }
    static func clamped(_ m: Int, _ part: PartOfDay) -> Int { let r = limits(part); return min(max(m, r.lowerBound), r.upperBound) }
    /// A fixed reference day, so the picker's range never moves.
    static func date(from minutes: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: 2001, month: 1, day: 1, hour: (minutes / 60) % 24, minute: minutes % 60)) ?? Date()
    }
    static func range(for part: PartOfDay) -> ClosedRange<Date> {
        let r = limits(part)
        return date(from: r.lowerBound)...date(from: r.upperBound)
    }
    static func minutes(from date: Date) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }
}


// MARK: - Copy a day (0.2)

/// "Copy Monday to …": the day's morning and evening (list, time, reminder on or off) go to the days ticked.
struct CopyDaySheet: View {
    let from: Int
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var to: Set<Int> = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.gap) {
                    Text("The morning and evening of \(Slot.dayNames[from - 1]) — list, time and reminder — go to the days you tick.")
                        .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: Theme.gap) {
                        quick("Mon–Fri", Set(1...5)); quick("Sat–Sun", [6, 7]); quick("All", Set(1...7))
                    }
                    ForEach(1...7, id: \.self) { d in
                        if d != from {
                            Button { if to.contains(d) { to.remove(d) } else { to.insert(d) } } label: {
                                HStack(spacing: 8) {
                                    IconBadge(symbol: "calendar", colour: Theme.plan, size: 30)
                                    Text(Slot.dayNames[d - 1]).font(.body).foregroundStyle(.primary)
                                    Spacer()
                                    Image(systemName: to.contains(d) ? "checkmark.square.fill" : "square").font(.title3)
                                        .foregroundStyle(Theme.ink(Theme.plan, scheme))
                                }
                                .padding(6)
                                .background(Theme.wash(Theme.plan, scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain).accessibilityIdentifier("copy-day-\(d)")
                        }
                    }
                }
                .padding(Theme.edge)
            }
            .background(Theme.page(scheme).ignoresSafeArea())
            .navigationTitle("Copy \(Slot.dayNames[from - 1])").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("copy-cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button(to.isEmpty ? "Save" : "Copy to \(to.count)") { save() }.fontWeight(.semibold).disabled(to.isEmpty).accessibilityIdentifier("copy-save")
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func quick(_ word: String, _ days: Set<Int>) -> some View {
        Button(word) { to = days.subtracting([from]) }
            .buttonStyle(.bordered).tint(Theme.plan).controlSize(.small).frame(maxWidth: .infinity)
    }

    private func save() {
        let days = Array(to)
        store.setWeek { $0.copy(day: from, to: days) }
        ReminderCenter.replan(store.data)
        dismiss()
    }
}

// MARK: - Away and holidays (0.2)

struct AwayAndHolidays: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var adding = false
    @State private var toRemove: AwaySpan?

    private var spans: [AwaySpan] {
        let today = Day.text(AppClock.now)
        return store.data.week.away.filter { $0.to >= today }.sorted { $0.from < $1.from }
    }
    private var nextHoliday: (String, String)? {
        var d = Day.text(AppClock.now)
        for _ in 0..<400 {
            if let n = SwedishHolidays.name(day: d) { return (d, n) }
            guard let next = Day.adding(d, days: 1) else { return nil }
            d = next
        }
        return nil
    }

    var body: some View {
        VStack(spacing: Theme.gap) {
            HStack(spacing: 8) {
                IconBadge(symbol: "airplane", colour: Theme.plan)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Days away").font(.subheadline.weight(.semibold))
                    Text("No walk-throughs, no reminders").font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
                Button { adding = true } label: { Label("Add", systemImage: "plus").font(.subheadline.weight(.semibold)) }
                    .buttonStyle(.borderedProminent).tint(Theme.plan).controlSize(.small).accessibilityIdentifier("plan-away-add")
            }
            ForEach(spans) { a in
                HStack(spacing: 8) {
                    Text("\(TodayScreen.dayWords(a.from)) \u{2013} \(TodayScreen.dayWords(a.to))").font(.subheadline)
                    Spacer()
                    Button("Remove") { toRemove = a }.font(.footnote.weight(.bold)).foregroundStyle(Theme.ink(Theme.warn, scheme))
                        .accessibilityIdentifier("plan-away-remove")
                }
                .padding(.horizontal, 6).padding(.vertical, 4)
                .background(Theme.card(scheme).opacity(0.7), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            HStack(spacing: 8) {
                IconBadge(symbol: "flag.fill", colour: Theme.history)
                VStack(alignment: .leading, spacing: 0) {
                    Toggle("Public holidays walk Sunday's lists", isOn: Binding(get: { store.data.week.holidaysAsSunday },
                                                                                 set: { v in store.setWeek { $0.holidaysAsSunday = v }; ReminderCenter.replan(store.data) }))
                        .font(.subheadline.weight(.semibold)).tint(Theme.plan).accessibilityIdentifier("plan-holidays")
                    if let (d, n) = nextHoliday { Text("Next: \(n), \(TodayScreen.dayWords(d))").font(.footnote).foregroundStyle(.secondary) }
                }
            }
        }
        .planCard()
        .sheet(isPresented: $adding) { AwaySheet() }
        .confirmationDialog("Remove these days away?", isPresented: Binding(get: { toRemove != nil }, set: { if !$0 { toRemove = nil } }), titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                if let a = toRemove { store.setWeek { $0.away.removeAll { $0 == a } }; ReminderCenter.replan(store.data) }
                toRemove = nil
            }
        }
    }
}

private struct AwaySheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var from = AppClock.now
    @State private var to = Calendar.current.date(byAdding: .day, value: 7, to: AppClock.now) ?? AppClock.now

    var body: some View {
        NavigationStack {
            VStack(spacing: Theme.gap) {
                HStack(spacing: 8) { IconBadge(symbol: "airplane.departure", colour: Theme.plan); DatePicker("First day away", selection: $from, displayedComponents: .date) }
                HStack(spacing: 8) { IconBadge(symbol: "airplane.arrival", colour: Theme.plan); DatePicker("Last day away", selection: $to, in: from..., displayedComponents: .date) }
                Text("Both days are included.").font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                Spacer()
            }
            .padding(Theme.edge)
            .background(Theme.page(scheme).ignoresSafeArea())
            .navigationTitle("Days away").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let span = AwaySpan(from: Day.text(from), to: Day.text(max(from, to)))
                        store.setWeek { if !$0.away.contains(span) { $0.away.append(span) } }
                        ReminderCenter.replan(store.data)
                        dismiss()
                    }.fontWeight(.semibold).accessibilityIdentifier("away-save")
                }
            }
        }
        .presentationDetents([.medium])
    }
}
