import SwiftUI
import WalkCore

/// One list: name, part, the steps in order. Works on a local draft; Save writes it, Cancel throws it away.
/// `embedded` = the middle column on iPad (the library is the third column, so no "Add steps" button here).
struct ListEditor: View {
    let listID: String
    var embedded: Bool
    @Binding var draftIDs: [String]
    @Binding var incoming: [String]
    var onOpenList: (String) -> Void
    var onRemoved: () -> Void

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var draft = WalkList()
    @State private var loaded = false
    @State private var editingStep: Step?
    @State private var showPicker = false
    @State private var confirmRemove = false
    @State private var dropping = false

    init(listID: String, embedded: Bool = false,
         draftIDs: Binding<[String]> = .constant([]), incoming: Binding<[String]> = .constant([]),
         onOpenList: @escaping (String) -> Void = { _ in }, onRemoved: @escaping () -> Void = {}) {
        self.listID = listID; self.embedded = embedded
        self._draftIDs = draftIDs; self._incoming = incoming
        self.onOpenList = onOpenList; self.onRemoved = onRemoved
    }

    private var stepCount: Int { store.data.steps(of: draft).count }
    private var footer: String {
        "\(Words.steps(stepCount)) · about \(store.data.minutes(of: draft)) min · Short version \(Words.steps(store.data.steps(of: draft).filter { $0.must }.count))"
    }
    private var places: Int { store.data.week.lists.values.filter { $0 == listID }.count }
    private var shownName: String { draft.name.trimmingCharacters(in: .whitespaces).isEmpty ? "Untitled list" : draft.name }

    var body: some View {
        VStack(spacing: Theme.gap) {
            if embedded { header }
            List {
                Section {
                    nameCard
                        .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 4, trailing: 0))
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }
                Section {
                    ForEach(draft.stepIDs, id: \.self) { id in
                        if let step = store.data.step(id) {
                            row(step)
                                .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 2, trailing: 0))
                                .listRowSeparator(.hidden)
                                .listRowBackground(Color.clear)
                        }
                    }
                    .onMove { draft.stepIDs.move(fromOffsets: $0, toOffset: $1) }
                } header: {
                    PartHeading(text: "Steps · touch and hold to move", colour: Theme.plan).lineLimit(1)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)

            if embedded { dropStrip }
            bottom
        }
        .padding(Theme.edge)
        .background(embedded ? Color.clear : Theme.page(scheme))
        .navigationTitle("Edit list")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(!embedded)
        .toolbar {
            if !embedded {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { cancel() }.keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("list-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.fontWeight(.semibold)
                        .accessibilityIdentifier("list-save")
                }
            }
        }
        .onAppear(perform: load)
        .onChange(of: draft.stepIDs) { draftIDs = draft.stepIDs }
        .onChange(of: incoming) { addIncoming() }
        .sheet(item: $editingStep) { s in
            StepEditor(step: s, onSavedAsNew: { old, new in replace(old, with: new) })
        }
        .sheet(isPresented: $showPicker) {
            NavigationStack {
                StepLibrary(alreadyIn: Set(draft.stepIDs), onPick: { add($0) })
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) { Button("Done") { showPicker = false }.fontWeight(.semibold) }
                    }
            }
        }
        .confirmationDialog(
            "Remove “\(shownName)”?", isPresented: $confirmRemove, titleVisibility: .visible
        ) {
            Button("Remove", role: .destructive) {
                store.remove(listID: listID)
                onRemoved()
                if !embedded { dismiss() }
            }
        } message: {
            Text("It is used in \(places == 1 ? "1 place" : "\(places) places"). Its steps stay in the library.")
        }
    }

    // MARK: pieces

    private var header: some View {
        HStack(spacing: Theme.gap) {
            Button("Cancel") { cancel() }
                .buttonStyle(.bordered).tint(Theme.plan).frame(maxWidth: .infinity)
                .accessibilityIdentifier("list-cancel")
            Button("Save") { save() }
                .buttonStyle(.borderedProminent).tint(Theme.plan).frame(maxWidth: .infinity)
                .accessibilityIdentifier("list-save")
        }
    }

    private var nameCard: some View {
        VStack(spacing: Theme.gap) {
            HStack(spacing: 8) {
                IconBadge(symbol: draft.part.symbol, colour: ListPalette.colour(listID))
                TextField("List name", text: $draft.name)
                    .font(.headline)
                    .accessibilityIdentifier("list-name")
            }
            Picker("Part of the day", selection: $draft.part) {
                ForEach(PartOfDay.allCases) { p in Text(p.word).tag(p) }
            }
            .pickerStyle(.segmented)
        }
        .planCard(ListPalette.colour(listID))
    }

    private func row(_ step: Step) -> some View {
        PlanStepRow(step: step)
            .padding(6)
            .background(Theme.wash(step.shownColour, scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
            .onTapGesture { editingStep = step }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("list-step-\(step.id)")
            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                Button(role: .destructive) { draft.stepIDs.removeAll { $0 == step.id } } label: {
                    Label("Remove from list", systemImage: "minus.circle")
                }
            }
    }

    private var dropStrip: some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.down.to.line").foregroundStyle(Theme.ink(Theme.plan, scheme))
            Text("Drop a step here, or tap + in the library").font(.footnote).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: 36)
        .background(Theme.wash(Theme.plan, scheme).opacity(dropping ? 2 : 1), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(Theme.plan.opacity(dropping ? 1 : 0.5), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
        .dropDestination(for: String.self) { ids, _ in
            ids.forEach { add($0) }
            return !ids.isEmpty
        } isTargeted: { dropping = $0 }
    }

    private var bottom: some View {
        VStack(spacing: Theme.gap) {
            Text(footer).font(.footnote).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
            if !embedded {
                Button { showPicker = true } label: { Label("Add steps", systemImage: "plus") }
                    .buttonStyle(MainButtonStyle(colour: Theme.plan))
                    .accessibilityIdentifier("list-add-steps")
            }
            HStack(spacing: Theme.gap) {
                Button { duplicate() } label: { Label("Duplicate list", systemImage: "plus.square.on.square") }
                    .buttonStyle(MainButtonStyle(colour: Theme.settings))
                    .accessibilityIdentifier("list-duplicate")
                Button { confirmRemove = true } label: { Label("Remove list", systemImage: "minus.circle") }
                    .buttonStyle(MainButtonStyle(colour: Theme.warn))
                    .accessibilityIdentifier("list-remove")
            }
        }
    }

    // MARK: actions

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard var l = store.data.list(listID) else { return }
        l.stepIDs = l.stepIDs.filter { store.data.step($0) != nil }
        draft = l
        draftIDs = l.stepIDs
    }

    private func add(_ id: String) {
        guard store.data.step(id) != nil, !draft.stepIDs.contains(id) else { return }
        draft.stepIDs.append(id)
    }

    private func addIncoming() {
        guard !incoming.isEmpty else { return }
        incoming.forEach { add($0) }
        incoming = []
    }

    private func replace(_ old: String, with new: String) {
        if let i = draft.stepIDs.firstIndex(of: old) { draft.stepIDs[i] = new }
        if var stored = store.data.list(listID), let i = stored.stepIDs.firstIndex(of: old) {
            stored.stepIDs[i] = new
            store.save(list: stored)
        }
    }

    private func save() {
        guard draft.id == listID else { if !embedded { dismiss() }; return }
        var l = draft
        l.name = l.name.trimmingCharacters(in: .whitespaces).isEmpty ? "Untitled list" : l.name.trimmingCharacters(in: .whitespaces)
        store.save(list: l)
        draft = l
        if !embedded { dismiss() }
    }

    private func cancel() {
        if embedded { loaded = false; load() } else { dismiss() }
    }

    private func duplicate() {
        let copy = WalkList(name: shownName + " copy", part: draft.part, stepIDs: draft.stepIDs)
        store.save(list: copy)
        onOpenList(copy.id)
    }
}
