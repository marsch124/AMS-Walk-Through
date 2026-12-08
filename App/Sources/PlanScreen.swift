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
                    ListEditor(listID: c.id, newList: newDraft, onOpenList: { open($0) })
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
                        ListEditor(listID: id, embedded: true, draftIDs: $draftIDs, incoming: $incoming, pending: $pending, newList: newDraft,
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
            Text("Tap a day's name to copy it to other days.").font(.caption).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            AwayAndHolidays()
        }
    }

    private var listsSection: some View {
        VStack(spacing: 4) {
            HStack {
                PartHeading(text: "Lists", colour: Theme.plan).lineLimit(1)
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
            ForEach(store.data.liveLists.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }) { l in
                Button { open(l.id) } label: { listRow(l) }
                    .buttonStyle(.plain).accessibilityIdentifier("plan-list-\(l.id)")
                    // Touch and hold a list: Duplicate in one tap (0.2).
                    .contextMenu {
                        Button { duplicate(l) } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
                    }
            }
        }
    }

    private func listRow(_ l: WalkList) -> some View {
        let c = ListPalette.colour(l.id)
        let places = store.data.week.lists.values.filter { $0 == l.id }.count
        let picked = sizeClass == .regular && selected == l.id
        let name = Text(l.name.isEmpty ? "Untitled list" : l.name)
            .font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
        let size = Text("\(Words.steps(store.data.steps(of: l).count)) · about \(store.data.minutes(of: l)) min")
            .font(.footnote).foregroundStyle(.secondary)
        let used = Text(places == 0 ? "not used" : (places == 1 ? "1 place" : "\(places) places"))
            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
        return HStack(spacing: 8) {
            IconBadge(symbol: l.part.symbol, colour: c)
            // Wide enough: everything on one line each. Too narrow (the iPad's left column): the places go under.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 0) { name.lineLimit(1).fixedSize(); size.lineLimit(1).fixedSize() }
                    Spacer(minLength: 4)
                    used
                }
                VStack(alignment: .leading, spacing: 0) {
                    name.lineLimit(2)
                    size.lineLimit(1).minimumScaleFactor(0.85)
                    used
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(6)
        .background(Theme.wash(c, scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(picked ? c : Color.clear, lineWidth: 2))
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
        let copy = WalkList(name: (l.name.isEmpty ? "Untitled list" : l.name) + " copy", part: l.part, stepIDs: l.stepIDs)
        store.save(list: copy)
        open(copy.id)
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
        let l = WalkList(name: r.name, part: r.part, stepIDs: ids)
        store.save(list: l)
        open(l.id)
    }

    private func applySwitch() {
        if let n = switchNew, n.id == switchTo { newDraft = n }
        switchNew = nil
        selected = switchTo
        switchTo = nil
        pending = nil
        askSwitch = false
    }

    private func newList() {
        let l = WalkList(name: "New list", part: .evening)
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
