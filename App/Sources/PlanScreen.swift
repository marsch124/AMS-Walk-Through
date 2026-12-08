import SwiftUI
import WalkCore

/// The Plan part: the week, the lists, the step library.
/// iPhone: one stack of pages. iPad: week | open list | step library, all visible at once.
struct PlanScreen: View {
    private enum Route: Hashable { case list(String), library }

    @EnvironmentObject private var store: Store
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.colorScheme) private var scheme
    private struct CoverID: Identifiable { let id: String }
    @State private var path: [Route] = []
    @State private var selected: String?
    @State private var draftIDs: [String] = []
    @State private var incoming: [String] = []
    @State private var pending: ListDraftState?
    @State private var switchTo: String?
    @State private var askSwitch = false
    @State private var coverList: String?
    @State private var newDraft: WalkList?
    @State private var switchNew: WalkList?      // a new list waiting for the answer to "Save the changes?"
    /// "Tuesday morning was … ; now …" after a day letter replaced another list (0.4).
    @State private var letterNote: String?

    var body: some View {
        if sizeClass == .regular { wide } else { narrow }
    }

    // MARK: iPhone

    private var narrow: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 8) {
                    weekSection
                    listsSection
                    libraryRow
                }
                .padding(Theme.edge)
            }
            .background(Theme.page(scheme).ignoresSafeArea())
            .navigationTitle("Plan")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .list: StepLibrary()
                case .library: StepLibrary()
                }
            }
            .fullScreenCover(item: Binding(get: { coverList.map { CoverID(id: $0) } }, set: { coverList = $0?.id })) { c in
                NavigationStack {
                    ListEditor(listID: c.id, newList: newDraft, onDraft: { openDraft($0) }, onOpenList: { open($0) })
                }
                .id(c.id)
            }
            .accessibilityIdentifier("plan-screen")
        }
    }

    private var libraryRow: some View {
        NavigationLink(value: Route.library) {
            HStack(spacing: 8) {
                IconBadge(symbol: "square.stack.3d.up.fill", colour: Theme.board)
                Text("Step library").font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                Spacer(minLength: 4)
                Text(Words.steps(store.data.liveSteps.count)).font(.caption).foregroundStyle(.secondary)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            .padding(6)
            .background(Theme.wash(Theme.board, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("plan-library")
    }

    // MARK: iPad

    private var wide: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 8) { weekSection; listsSection }.padding(Theme.edge)
                }
                .frame(width: geo.size.width * 0.34)
                Divider()
                Group {
                    if let id = selected, store.data.list(id) != nil || newDraft?.id == id {
                        ListEditor(listID: id, embedded: true, draftIDs: $draftIDs, incoming: $incoming, pending: $pending, newList: newDraft, onDraft: { openDraft($0) },
                                   onOpenList: { open($0) }, onRemoved: { selected = nil; pending = nil })
                            .id(id)
                    } else {
                        VStack(spacing: 6) {
                            Image(systemName: "list.bullet.rectangle.fill").font(.largeTitle)
                                .foregroundStyle(Theme.ink(Theme.plan, scheme))
                            Text("Pick a list on the left, or make a new one.")
                                .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        }
                        .padding(Theme.edge)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .frame(maxWidth: .infinity)
                Divider()
                StepLibrary(embedded: true,
                            alreadyIn: selected == nil ? [] : Set(draftIDs),
                            onPick: { id in if selected != nil { incoming.append(id) } })
                    .frame(width: geo.size.width * 0.32)
            }
        }
        .background(Theme.page(scheme).ignoresSafeArea())
        .accessibilityIdentifier("plan-screen")
        .confirmationDialog("Save the changes to “\(pending?.draft.name ?? "")”?", isPresented: $askSwitch, titleVisibility: .visible) {
            Button("Save") {
                if let p = pending { _ = ListEditor.commit(p, store: store) }
                applySwitch()
            }
            Button("Discard changes", role: .destructive) { applySwitch() }
            Button("Keep editing", role: .cancel) { switchTo = nil; switchNew = nil }
        }
    }

    // MARK: shared pieces

    private var weekSection: some View {
        VStack(spacing: 4) {
            PartHeading(text: "Week", colour: Theme.plan).lineLimit(1)
            WeekGridView(selectedListID: selected, onOpenList: { open($0) })
                .planCard()
            Text("Tap a place to pick its list and time. Tap a day's name to copy that day to other days.").font(.caption).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            AwayAndHolidays()
        }
    }

    private var listsSection: some View {
        VStack(spacing: 4) {
            PartHeading(text: "Your lists \u{2014} and when they run", colour: Theme.plan).lineLimit(2)
            HStack {
                Spacer(minLength: 0)
                Menu {
                    ForEach(ReadyMade.all) { r in
                        Button { addReadyMade(r) } label: { Label(r.name + " \u{00B7} " + Words.steps(r.steps.count), systemImage: r.part.symbol) }
                    }
                } label: { Label("Ready-made", systemImage: "wand.and.stars").font(.subheadline.weight(.semibold)) }
                    .buttonStyle(.bordered).tint(Theme.plan).controlSize(.small)
                    .accessibilityIdentifier("plan-ready-made")
                Button { newList() } label: { Label("New list", systemImage: "plus").font(.subheadline.weight(.semibold)) }
                    .buttonStyle(.borderedProminent).tint(Theme.plan).controlSize(.small)
                    .accessibilityIdentifier("plan-new-list")
            }
            // Mornings first, then evenings (0.4).
            if let n = letterNote { NoticeStrip(text: n, colour: Theme.plan).accessibilityIdentifier("plan-letter-note") }
            ForEach(store.data.liveLists.sorted {
                if $0.part != $1.part { return $0.part == .morning }
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }) { l in
                listRow(l)
                    // Touch and hold a list: Duplicate in one tap (0.2).
                    .contextMenu {
                        Button { duplicate(l) } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
                    }
            }
            Text("A filled letter = the list runs that day. Tap a letter to put the list on that day or take it off.")
                .font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// A list card (0.4, his pick B): name, time, steps and minutes, and the seven day letters it runs on.
    private func listRow(_ l: WalkList) -> some View {
        let week = store.data.week
        let days = week.days(of: l.id, part: l.part)
        let picked = sizeClass == .regular && selected == l.id
        let ink = Theme.onFill(l.part, scheme)
        let when = days.isEmpty ? "not planned" : Words.clock(week.usualTime(of: l.id, part: l.part))
        return VStack(alignment: .leading, spacing: 5) {
            Button { open(l.id) } label: {
                HStack(spacing: 8) {
                    IconBadge(symbol: l.part.symbol, colour: Theme.strong(l.part).mix(with: .black, by: 0.1), size: 30)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(l.name.isEmpty ? "Untitled list" : l.name).font(.subheadline.weight(.semibold)).foregroundStyle(ink).lineLimit(2)
                        Text("\(l.part.word) \u{00B7} \(when) \u{00B7} \(Words.steps(store.data.steps(of: l).count)) \u{00B7} about \(store.data.minutes(of: l)) min")
                            .font(.caption).foregroundStyle(ink.opacity(0.8)).lineLimit(2).minimumScaleFactor(0.85)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(ink.opacity(0.7))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityIdentifier("plan-list-\(l.id)")
            HStack(spacing: 4) {
                ForEach(1...7, id: \.self) { d in
                    let on = days.contains(d)
                    Button { toggle(l, day: d, on: !on) } label: {
                        Text(String(Slot.dayShort[d - 1].prefix(1)))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(on ? Theme.fill(l.part, scheme) : ink)
                            .frame(maxWidth: 30, minHeight: 26)
                            .background(on ? ink : Theme.card(scheme).opacity(0.8), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(Slot.dayNames[d - 1]) \(l.part.lower), \(on ? "on" : "off")")
                    .accessibilityIdentifier("plan-day-\(l.id)-\(d)")
                }
            }
        }
        .padding(7)
        .background(Theme.soft(l.part, scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(picked ? Theme.strong(l.part) : Color.clear, lineWidth: 2))
    }

    /// A tap on a day letter: the list goes on that day (replacing the one there) or comes off it.
    private func toggle(_ l: WalkList, day: Int, on: Bool) {
        var replaced: String?
        store.setWeek { replaced = $0.setDay(day, list: l.id, part: l.part, on: on) }
        ReminderCenter.replan(store.data)
        if let r = replaced, let old = store.data.list(r) {
            letterNote = "\(Slot.dayNames[day - 1]) \(l.part.lower) was \u{201C}\(old.name)\u{201D}; now \u{201C}\(l.name)\u{201D}."
        } else { letterNote = nil }
    }

    // MARK: actions

    private func open(_ id: String) {
        if sizeClass == .regular {
            switchNew = nil
            if pending != nil && id != selected { switchTo = id; askSwitch = true } else { selected = id }
        } else {
            // A short wait lets a closing sheet or the open editor finish first.
            coverList = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { coverList = id }
        }
    }

    private func duplicate(_ l: WalkList) {
        // 0.4 fix: the copy is a draft until Save — Cancel keeps nothing (before, Cancel kept the copy).
        let copy = WalkList(name: (l.name.isEmpty ? "Untitled list" : l.name) + " copy", part: l.part, stepIDs: l.stepIDs)
        openDraft(copy)
    }

    /// A ready-made list (0.2): its steps come from the library, missing ones are added from the examples.
    private func addReadyMade(_ r: ReadyMade) {
        let examples = WalkData.examples()
        var ids: [String] = []
        for sid in r.steps {
            guard let ex = examples.step(sid) else { continue }
            // Already in the library (same app, page and words)? Use that one.
            if let have = store.data.liveSteps.first(where: { $0.id == sid || ($0.app == ex.app && $0.link == ex.link && $0.title == ex.title && $0.line == ex.line) }) {
                ids.append(have.id)
            } else {
                var n = ex; n.id = newID("step"); n.meta = Meta()
                store.save(step: n); ids.append(n.id)
            }
        }
        // 0.4: the list itself is kept only after Save (the steps it needs are already in the library).
        openDraft(WalkList(name: r.name, part: r.part, stepIDs: ids))
    }

    private func applySwitch() {
        if let n = switchNew, n.id == switchTo { newDraft = n }
        switchNew = nil
        selected = switchTo
        switchTo = nil
        pending = nil
        askSwitch = false
    }

    private func newList() { openDraft(WalkList(name: "New list", part: .evening)) }

    /// Opens a list that is not saved yet (new, duplicate, ready-made): Save keeps it, Cancel drops it.
    private func openDraft(_ l: WalkList) {
        // With unsaved changes open, the draft on screen must stay until the person has answered.
        if pending != nil { switchNew = l; switchTo = l.id; askSwitch = true } else { newDraft = l; open(l.id) }
    }
}


/// Ready-made lists (0.2): Workday, Weekend, Travel day — built from the example steps.
struct ReadyMade: Identifiable {
    let name: String
    let part: PartOfDay
    let steps: [String]
    var id: String { name }
    static let all = [
        ReadyMade(name: "Workday evening", part: .evening, steps: ["step_habits", "step_tasks", "step_cal", "step_diary", "step_night"]),
        ReadyMade(name: "Workday morning", part: .morning, steps: ["step_weather", "step_caltoday", "step_training", "step_tasks"]),
        ReadyMade(name: "Weekend morning", part: .morning, steps: ["step_weather", "step_caltoday", "step_reading"]),
        ReadyMade(name: "Weekend evening", part: .evening, steps: ["step_habits", "step_inbox", "step_seed", "step_diary", "step_night"]),
        ReadyMade(name: "Travel day", part: .morning, steps: ["step_weather", "step_caltoday", "step_parcels", "step_tasks"]),
    ]
}
