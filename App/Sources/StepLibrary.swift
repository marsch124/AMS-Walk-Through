import SwiftUI
import WalkCore

/// One step as a row: large badge in its colour, title, line, a star when it is a must step, minutes.
struct PlanStepRow: View {
    let step: Step
    var usedIn: Int?
    @Environment(\.colorScheme) private var scheme
    init(step: Step, usedIn: Int? = nil) { self.step = step; self.usedIn = usedIn }

    var body: some View {
        HStack(spacing: 8) {
            step.icon()
            // Wide enough: star and minutes on the right. Too narrow (the iPad's columns): they go under the
            // words and the words may take two lines, so two steps never read the same cut-off name.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 0) {
                        titleText.lineLimit(1).fixedSize()
                        if !step.line.isEmpty { lineText.lineLimit(1).fixedSize() }
                        if usedIn != nil { usedText }
                    }
                    Spacer(minLength: 4)
                    star
                    minutesText
                }
                VStack(alignment: .leading, spacing: 0) {
                    titleText.lineLimit(2)
                    if !step.line.isEmpty { lineText.lineLimit(2) }
                    HStack(spacing: 4) {
                        star
                        minutesText
                        if usedIn != nil { Text("\u{00B7}").font(.caption2).foregroundStyle(.secondary); usedText }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var titleText: some View {
        Text(step.title.isEmpty ? "Untitled step" : step.title)
            .font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
    }
    private var lineText: some View { Text(step.line).font(.footnote).foregroundStyle(.secondary) }
    private var usedText: some View {
        let n = usedIn ?? 0
        return Text(n == 0 ? "in no list" : (n == 1 ? "in 1 list" : "in \(n) lists"))
            .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
    }
    private var minutesText: some View {
        Text("\(step.minutes) min" + (step.repeats.short.isEmpty ? "" : " \u{00B7} " + step.repeats.short)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
    }
    @ViewBuilder private var star: some View {
        if step.must {
            Image(systemName: "star.fill").font(.caption)
                .foregroundStyle(Theme.ink(Theme.plan, scheme))
                .accessibilityLabel("Must step")
        }
    }
}

/// Every step of the shared library. With `onPick` each row has a "+" (a tick when it is already in the list).
struct StepLibrary: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    var embedded = false
    var alreadyIn: Set<String> = []
    var onPick: ((String) -> Void)? = nil
    @State private var query = ""
    @State private var editing: Step?
    @State private var toRemove: Step?

    private var shown: [Step] {
        let all = store.data.liveSteps.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        let q = query.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return all }
        return all.filter {
            $0.title.localizedCaseInsensitiveContains(q) || $0.line.localizedCaseInsensitiveContains(q) || $0.appName.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        VStack(spacing: Theme.gap) {
            if embedded { PartHeading(text: "Step library", colour: Theme.plan).lineLimit(1) }
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search steps", text: $query)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .textFieldStyle(.plain)   // the search card is its frame
                    .accessibilityIdentifier("library-search")
                if !query.isEmpty {
                    Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                        .buttonStyle(.plain).accessibilityLabel("Clear search")
                }
            }
            .padding(8)
            .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            Button { editing = Step(minutes: 2) } label: { Label("New step", systemImage: "plus") }
                .buttonStyle(MainButtonStyle(colour: Theme.plan))
                .accessibilityIdentifier("library-new-step")

            if shown.isEmpty {
                Text(query.isEmpty ? "No steps yet. Make the first one." : "No step matches.")
                    .font(.footnote).foregroundStyle(.secondary).padding(.top, 8)
                Spacer(minLength: 0)
            } else {
                List {
                    ForEach(shown) { step in
                        row(step)
                            .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 2, trailing: 0))
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) { toRemove = step } label: {
                                    Label("Remove", systemImage: "minus.circle")
                                }
                            }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .padding(Theme.edge)
        .background(embedded ? Color.clear : Theme.page(scheme))
        .navigationTitle(onPick == nil ? "Step library" : "Add steps")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { s in StepEditor(step: s) }
        .confirmationDialog(
            "Remove “\(toRemove?.title ?? "")”?",
            isPresented: Binding(get: { toRemove != nil }, set: { if !$0 { toRemove = nil } }),
            titleVisibility: .visible,
            presenting: toRemove
        ) { s in
            Button("Remove", role: .destructive) { store.remove(stepID: s.id) }
        } message: { s in
            let n = store.data.listsUsing(s.id).count
            Text(n == 0 ? "It is not used in any list."
                 : "It is used in \(n == 1 ? "1 list" : "\(n) lists"). It leaves the library and these lists.")
        }
        .accessibilityIdentifier("library-screen")
    }

    private func row(_ step: Step) -> some View {
        let c = step.shownColour
        return HStack(spacing: 6) {
            PlanStepRow(step: step, usedIn: store.data.listsUsing(step.id).count)
                .contentShape(Rectangle())
                .onTapGesture { editing = step }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("library-step-\(step.id)")
                .draggable(step.id)
            if onPick != nil {
                if alreadyIn.contains(step.id) {
                    Image(systemName: "checkmark").font(.headline)
                        .foregroundStyle(Theme.ink(Theme.plan, scheme))
                        .frame(width: 30, height: 30)
                        .accessibilityLabel("Already in the list")
                } else {
                    Button { onPick?(step.id) } label: {
                        Image(systemName: "plus").font(.headline).foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(Theme.plan, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Add to list")
                    .accessibilityIdentifier("library-add-\(step.id)")
                }
            }
        }
        .padding(6)
        .background(Theme.wash(c, scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
