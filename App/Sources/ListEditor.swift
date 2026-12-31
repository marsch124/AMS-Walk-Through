import SwiftUI
import WalkCore

/// An unsaved draft of a list plus the list as it was loaded (what the user did NOT change is taken from the store on Save).
struct ListDraftState {
    var draft: WalkList
    var original: WalkList
    var isNew = false
}

/// One list: name, part, the steps in order. Works on a local draft; Save writes it, Cancel throws it away.
/// `embedded` = the middle column on iPad (the library is the third column, so no "Add steps" button here).
struct ListEditor: View {
    let listID: String
    var embedded: Bool
    @Binding var draftIDs: [String]
    @Binding var incoming: [String]
    @Binding var pending: ListDraftState?
    var newList: WalkList?
    /// Opens an unsaved list (0.4: Duplicate keeps the copy only after Save).
    var onDraft: ((WalkList) -> Void)?
    var onOpenList: (String) -> Void
    var onRemoved: () -> Void

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var draft = WalkList()
    @State private var original = WalkList()
    @State private var removedNote = false
    @State private var loaded = false
    @State private var editingStep: Step?
    @State private var showPicker = false
    @State private var confirmRemove = false
    @State private var dropping = false
    @State private var trying = false

    init(listID: String, embedded: Bool = false,
         draftIDs: Binding<[String]> = .constant([]), incoming: Binding<[String]> = .constant([]),
         pending: Binding<ListDraftState?> = .constant(nil), newList: WalkList? = nil,
         onDraft: ((WalkList) -> Void)? = nil,
         onOpenList: @escaping (String) -> Void = { _ in }, onRemoved: @escaping () -> Void = {}) {
        self.listID = listID; self.embedded = embedded
        self._draftIDs = draftIDs; self._incoming = incoming; self._pending = pending; self.newList = newList
        self.onDraft = onDraft
        self.onOpenList = onOpenList; self.onRemoved = onRemoved
    }

    private var stepCount: Int { store.data.steps(of: draft).count }
    private var footer: String {
        "\(Words.steps(stepCount)) · about \(store.data.minutes(of: draft)) min · Short version \(Words.steps(store.data.steps(of: draft).filter { $0.must }.count))"
    }
    private var isNew: Bool { store.data.list(listID) == nil && newList?.id == listID }
    private var hasChanges: Bool {
        loaded && draft.id == listID && (isNew || draft.name != original.name || draft.part != original.part || draft.stepIDs != original.stepIDs)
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
                    PartHeading(text: "Steps · touch and hold to move", colour: Theme.plan).lineLimit(2)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            // iPad: a step dragged from the library may be let go anywhere on the list (0.2).
            .dropDestination(for: String.self) { ids, _ in
                ids.forEach { add($0) }
                return !ids.isEmpty
            } isTargeted: { dropping = $0 }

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
        .onChange(of: draft) { publish() }
        .onChange(of: original) { publish() }
        .onChange(of: incoming) { addIncoming() }
        .sheet(item: $editingStep) { s in
            StepEditor(step: s, onSavedAsNew: { old, new in replace(old, with: new) })
        }
        .fullScreenCover(isPresented: $trying) { TryList(name: shownName, steps: store.data.steps(of: draft)) }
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
                ReminderCenter.replan(store.data)
                pending = nil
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
                TextField("List name", text: $draft.name).textFieldStyle(.seen)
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
            Text("Drop a step here, or tap + in the library").font(.footnote).foregroundStyle(.secondary)
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 6).padding(.vertical, 4)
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
            if removedNote {
                Text("This list was removed on another device.").font(.footnote.weight(.semibold)).foregroundStyle(Theme.warn)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.gap) { addButton; tryButton }
                VStack(spacing: Theme.gap) { addButton; tryButton }
            }
            // Side by side when both fit on one line each; one under the other when not (the iPad's middle column).
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.gap) { duplicateButton; removeButton }
                VStack(spacing: Theme.gap) { duplicateButton; removeButton }
            }
        }
    }

    @ViewBuilder private var addButton: some View {
        if !embedded {
            Button { showPicker = true } label: { Label("Add steps", systemImage: "plus").lineLimit(1).fixedSize() }
                .buttonStyle(MainButtonStyle(colour: Theme.plan))
                .accessibilityIdentifier("list-add-steps")
        }
    }
    /// Walk the list as it stands now, without saving anything and without opening any app (0.2).
    private var tryButton: some View {
        Button { trying = true } label: { Label("Try it", systemImage: "play.fill").lineLimit(1).fixedSize() }
            .buttonStyle(MainButtonStyle(colour: Theme.today))
            .disabled(stepCount == 0)
            .accessibilityIdentifier("list-try")
    }

    private var duplicateButton: some View {
        Button { duplicate() } label: {
            Label(hasChanges ? "Duplicate list (save first)" : "Duplicate list", systemImage: "plus.square.on.square")
                .lineLimit(1).fixedSize()
        }
        .disabled(hasChanges)
        .buttonStyle(MainButtonStyle(colour: Theme.settings))
        .accessibilityIdentifier("list-duplicate")
    }

    private var removeButton: some View {
        Button { confirmRemove = true } label: { Label("Remove list", systemImage: "minus.circle").lineLimit(1).fixedSize() }
            .buttonStyle(MainButtonStyle(colour: Theme.warn))
            .accessibilityIdentifier("list-remove")
    }

    // MARK: actions

    private func load() {
        guard !loaded else { return }
        loaded = true
        guard var l = store.data.list(listID) ?? newList.flatMap({ $0.id == listID ? $0 : nil }) else { return }
        l.stepIDs = l.stepIDs.filter { store.data.step($0) != nil }
        draft = l
        original = l
        draftIDs = l.stepIDs
        removedNote = false
        publish()
    }

    private func publish() {
        pending = hasChanges ? ListDraftState(draft: draft, original: original, isNew: isNew) : nil
    }

    /// Writes a draft. Fields the user did not change come from the stored list if that is newer; no duplicate steps;
    /// a list that was removed meanwhile is never brought back (returns false).
    @MainActor
    static func commit(_ s: ListDraftState, store: Store) -> Bool {
        let known = store.data.lists.contains { $0.id == s.draft.id }
        if s.isNew && !known {
            var l = s.draft
            let n = l.name.trimmingCharacters(in: .whitespaces)
            l.name = n.isEmpty ? "Untitled list" : n
            var seen = Set<String>()
            l.stepIDs = l.stepIDs.filter { seen.insert($0).inserted }
            store.save(list: l)
            ReminderCenter.replan(store.data)
            return true
        }
        guard let stored = store.data.list(s.draft.id) else { return false }
        var l = s.draft
        if stored.meta.modifiedAt > s.original.meta.modifiedAt {
            if l.name == s.original.name { l.name = stored.name }
            if l.part == s.original.part { l.part = stored.part }
            if l.stepIDs == s.original.stepIDs { l.stepIDs = stored.stepIDs }
        }
        var seen = Set<String>()
        l.stepIDs = l.stepIDs.filter { seen.insert($0).inserted }
        let n = l.name.trimmingCharacters(in: .whitespaces)
        l.name = n.isEmpty ? "Untitled list" : n
        l.meta = stored.meta
        store.save(list: l)
        ReminderCenter.replan(store.data)
        return true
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
        if draft.stepIDs.contains(new) { draft.stepIDs.removeAll { $0 == old } }
        else if let i = draft.stepIDs.firstIndex(of: old) { draft.stepIDs[i] = new }
        if var stored = store.data.list(listID), let i = stored.stepIDs.firstIndex(of: old) {
            if stored.stepIDs.contains(new) { stored.stepIDs.remove(at: i) } else { stored.stepIDs[i] = new }
            store.save(list: stored)
        }
    }

    private func save() {
        guard draft.id == listID else { if !embedded { dismiss() }; return }
        if ListEditor.commit(ListDraftState(draft: draft, original: original, isNew: isNew), store: store) {
            if embedded { loaded = false; load() } else { dismiss() }
        } else {
            removedNote = true
        }
    }

    private func cancel() {
        if embedded { if isNew { onRemoved() } else { loaded = false; load() } } else { dismiss() }
    }

    private func duplicate() {
        // 0.4: the copy is a draft until Save (Plan's openDraft); without that path it is saved as before.
        let copy = WalkList(name: shownName + " copy", part: draft.part, stepIDs: draft.stepIDs)
        if let onDraft { onDraft(copy) } else { store.save(list: copy); onOpenList(copy.id) }
    }
}


/// "Try it" (0.2): the list's step cards one after another, as the walk-through will show them.
/// Nothing is saved and no app is opened.
struct TryList: View {
    let name: String
    let steps: [Step]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var at = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: Theme.gap) {
                Text("Trying it out \u{00B7} nothing is saved, no app opens").font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.ink(Theme.today, scheme)).accessibilityIdentifier("try-note")
                if at < steps.count {
                    let s = steps[at], c = s.shownColour
                    let left = steps.dropFirst(at).reduce(0) { $0 + max(0, $1.minutes) }
                    VStack(spacing: 8) {
                        Text("Step \(at + 1) of \(steps.count) \u{00B7} about \(left) min left").font(.footnote.weight(.semibold)).opacity(0.92)
                        Image(systemName: s.shownSymbol).font(.system(size: 42, weight: .semibold))
                            .frame(width: 88, height: 88).background(.white.opacity(0.22), in: Circle())
                        Text(s.title).font(.largeTitle.weight(.heavy)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.6)
                        if !s.line.isEmpty { Text(s.line).font(.title3).multilineTextAlignment(.center) }
                        if !s.must { Text("Optional \u{00B7} left out of the Short version").font(.footnote).opacity(0.9) }
                        Spacer(minLength: 10)
                        Text(s.openWords).font(.title3.weight(.bold)).foregroundStyle(c)
                            .frame(maxWidth: .infinity).padding(.vertical, 13)
                            .background(.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .foregroundStyle(.white).padding(14)
                    .frame(maxWidth: 560, minHeight: 420)
                    .background(c, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 54)).foregroundStyle(Theme.done)
                        Text("That was \u{201C}\(name)\u{201D}").font(.title2.weight(.heavy))
                        Text("\(Words.steps(steps.count)) \u{00B7} about \(steps.reduce(0) { $0 + max(0, $1.minutes) }) min").font(.title3)
                    }
                    .frame(maxWidth: .infinity, minHeight: 300)
                }
                HStack(spacing: Theme.gap) {
                    Button { at = max(0, at - 1) } label: { Label("Back", systemImage: "chevron.left") }
                        .buttonStyle(MainButtonStyle(colour: Theme.settings)).disabled(at == 0)
                    Button { at = min(steps.count, at + 1) } label: { Label("Next", systemImage: "chevron.right") }
                        .buttonStyle(MainButtonStyle(colour: Theme.today)).disabled(at >= steps.count)
                        .keyboardShortcut(.space, modifiers: []).accessibilityIdentifier("try-next")
                }
                Spacer(minLength: 0)
            }
            .padding(Theme.edge)
            .frame(maxWidth: .infinity)
            .background(Theme.page(scheme).ignoresSafeArea())
            .navigationTitle("Try \u{201C}\(name)\u{201D}").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("try-done") } }
        }
    }
}
