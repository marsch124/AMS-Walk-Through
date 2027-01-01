import SwiftUI
import WalkCore

/// Make or change one step. Everything is picked, not typed, except the words.
/// `onSavedAsNew(oldID, newID)` is given when the editor was opened from a list: "Save as a new step" then
/// replaces the old step in that list only.
struct StepEditor: View {
    let original: Step
    var onSavedAsNew: ((String, String) -> Void)?
    /// Called with the step after a plain Save (0.4: a new step from "Add a step for today" joins today's walk-through).
    var onSaved: ((Step) -> Void)?

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    private let initialKey: String
    /// "" = no app, "other" = another app, else a key of `AppCatalog`.
    @State private var appKey: String
    @State private var otherName: String
    @State private var otherLink: String
    @State private var link: String
    @State private var title: String
    @State private var line: String
    @State private var must: Bool
    @State private var minutes: Int
    @State private var tile: String
    @State private var repeats: StepRepeat
    @State private var autoTitle: String
    @State private var askWhere = false
    @State private var askGone = false
    @State private var wasStored = false
    @State private var appSearch = ""
    @State private var tileSearch = ""

    init(step: Step, onSavedAsNew: ((String, String) -> Void)? = nil, onSaved: ((Step) -> Void)? = nil) {
        original = step
        self.onSavedAsNew = onSavedAsNew
        self.onSaved = onSaved
        let known = AppCatalog.entry(step.app) != nil
        let key = known ? step.app : (step.link.isEmpty ? "" : "other")
        initialKey = key
        _appKey = State(initialValue: key)
        _otherName = State(initialValue: key == "other" ? step.title : "")
        _otherLink = State(initialValue: key == "other" ? step.link : "")
        _link = State(initialValue: known ? step.link : "")
        _title = State(initialValue: step.title)
        _line = State(initialValue: step.line)
        _must = State(initialValue: step.must)
        _minutes = State(initialValue: min(30, max(1, step.minutes)))
        _tile = State(initialValue: step.tile)
        _repeats = State(initialValue: step.repeats)
        _autoTitle = State(initialValue: AppCatalog.entry(step.app)?.name ?? "")
    }

    private var entry: AppEntry? { AppCatalog.entry(appKey) }
    private var exists: Bool { store.data.step(original.id) != nil }
    private let columns = [GridItem(.adaptive(minimum: 76), spacing: 4)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.gap) {
                    PartHeading(text: "App", colour: Theme.plan)
                    appGrid
                    if let entry { pageSection(entry) }
                    if appKey == "other" { otherSection }
                    PartHeading(text: "On the card", colour: Theme.plan)
                    wordsCard
                    mustCard
                    minutesCard
                    repeatsCard
                    PartHeading(text: "Tile", colour: Theme.plan)
                    tileGrid
                }
                .padding(Theme.edge)
            }
            .background(Theme.page(scheme).ignoresSafeArea())
            .navigationTitle(exists ? "Edit step" : "New step")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("step-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.fontWeight(.semibold)
                        .accessibilityIdentifier("step-save")
                }
            }
            .onAppear { wasStored = exists }
            .confirmationDialog(
                "Change this step?", isPresented: $askWhere, titleVisibility: .visible
            ) {
                Button("Change it everywhere") { store.save(step: built()); dismiss() }
                Button(onSavedAsNew != nil ? "Save as a new step for this list" : "Save as a new step in the library") { saveAsNew() }
            } message: {
                Text("“\(original.title)” is used in \(store.data.listsUsing(original.id).count) lists.")
            }
            .confirmationDialog(
                "This step was removed on another device.", isPresented: $askGone, titleVisibility: .visible
            ) {
                Button("Save it as a new step") { saveAsNew() }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    // MARK: (a) the app

    private var appGrid: some View {
        VStack(spacing: Theme.gap) {
            GridSearch(text: $appSearch, prompt: "Search apps", id: "step-app-search")
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(GridPick.apps(appSearch), id: \.self) { key in
                    if let a = AppCatalog.entry(key) {
                        appCell(key: a.key, id: a.key, name: a.name, symbol: a.symbol, colour: a.colour)
                    } else if key == "other" {
                        appCell(key: "other", id: "other", name: "Another app", symbol: "arrow.up.forward.app.fill", colour: Theme.history)
                    } else {
                        appCell(key: "", id: "none", name: "No app, just a tick", symbol: AppCatalog.plainSymbol, colour: Color(hex: AppCatalog.plainHex))
                    }
                }
            }
        }
        .planCard()
    }

    private func appCell(key: String, id: String, name: String, symbol: String, colour: Color) -> some View {
        let on = appKey == key
        return Button { pick(key) } label: {
            VStack(spacing: 2) {
                AppIconView(app: key, symbol: symbol, colour: colour)
                Text(name).font(.caption2).foregroundStyle(.primary)
                    .multilineTextAlignment(.center).lineLimit(2, reservesSpace: true)
            }
            .padding(4)
            .frame(maxWidth: .infinity)
            .background(on ? Theme.wash(colour, scheme) : Color.clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(on ? colour : Color.clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("step-app-\(id)")
    }

    // MARK: (b) the page

    private func pageSection(_ e: AppEntry) -> some View {
        VStack(spacing: Theme.gap) {
            PartHeading(text: "Page to open in \(e.name)", colour: Theme.plan).lineLimit(1)
            if e.links.isEmpty {
                Text("\(e.name) has no pages to pick. It just opens.").font(.footnote).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ForEach(e.links) { l in
                    Button { link = l.url } label: {
                        HStack(spacing: 8) {
                            IconBadge(symbol: "doc.text.fill", colour: e.colour)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(l.name).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                                Text(l.url).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                            }
                            Spacer(minLength: 4)
                            if link == l.url { Image(systemName: "checkmark").font(.headline).foregroundStyle(Theme.ink(Theme.plan, scheme)) }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .planCard(e.colour)
    }

    private var otherSection: some View {
        VStack(spacing: Theme.gap) {
            field(symbol: "app.badge.fill", colour: Theme.history) {
                TextField("Name of the app", text: $otherName).textFieldStyle(.seen)
                    .onChange(of: otherName) { retitle(otherName) }
            }
            field(symbol: "link", colour: Theme.settings) {
                TextField("myapp://page", text: $otherLink).textFieldStyle(.seen)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
            }
            Text("The address the other app answers to. Ask Claude if you do not know it.")
                .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
        }
        .planCard(Theme.history)
    }

    // MARK: (c) to (e)

    private var wordsCard: some View {
        VStack(spacing: Theme.gap) {
            field(symbol: "textformat", colour: Theme.today) {
                TextField("Title", text: $title).textFieldStyle(.seen).accessibilityIdentifier("step-title")
            }
            field(symbol: "text.alignleft", colour: Theme.board) {
                TextField("What to do there", text: $line).textFieldStyle(.seen).accessibilityIdentifier("step-line")
            }
        }
        .planCard()
    }

    private var mustCard: some View {
        VStack(spacing: 2) {
            HStack(spacing: 8) {
                IconBadge(symbol: "star.fill", colour: Theme.plan)
                Toggle("Must step", isOn: $must).tint(Theme.plan).accessibilityIdentifier("step-must")
            }
            Text("Must steps stay in the Short version.").font(.footnote).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .planCard()
    }

    private var minutesCard: some View {
        HStack(spacing: 8) {
            IconBadge(symbol: "clock.fill", colour: Theme.settings)
            Stepper(value: $minutes, in: 1...30) { Text("About \(minutes) min") }
                .accessibilityIdentifier("step-minutes")
        }
        .planCard()
    }

    /// How often (0.2): every time, even or odd weeks, or the first of its weekday in the month.
    private var repeatsCard: some View {
        VStack(spacing: 2) {
            HStack(spacing: 8) {
                IconBadge(symbol: "repeat", colour: Theme.history)
                let thisWeek = StepRepeat.everyOther(startingWeekOf: AppClock.now)
                let nextWeek: StepRepeat = thisWeek == .evenWeeks ? .oddWeeks : .evenWeeks
                Picker("How often", selection: $repeats) {
                    Text(StepRepeat.always.words).tag(StepRepeat.always)
                    Text("Every other week, this week on").tag(thisWeek)
                    Text("Every other week, next week on").tag(nextWeek)
                    Text(StepRepeat.monthFirst.words).tag(StepRepeat.monthFirst)
                }
                .tint(Theme.ink(Theme.plan, scheme))
                .accessibilityIdentifier("step-repeats")
            }
            Text(repeats == .monthFirst ? "Only on the first of that weekday in a month (day 1 to 7)."
                 : repeats == .always ? "In every walk-through of its lists."
                 : "Every other week: \(repeats == StepRepeat.everyOther(startingWeekOf: AppClock.now) ? "this week" : "next week"), then every second week.")
                .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
        }
        .planCard()
    }

    private var tileGrid: some View {
        VStack(spacing: Theme.gap) {
            GridSearch(text: $tileSearch, prompt: "Search tiles", id: "step-tile-search")
            let keys = GridPick.tiles(tileSearch)
            if keys.isEmpty {
                Text("No tile has \u{201C}\(tileSearch)\u{201D} in its name.").font(.footnote).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(keys, id: \.self) { key in
                    if let t = TileCatalog.entry(key) {
                        tileCell(key: t.key, name: t.name, symbol: t.symbol, colour: t.colour)
                    } else {
                        tileCell(key: "", name: "None", symbol: "rectangle.dashed", colour: Theme.settings)
                    }
                }
            }
        }
        .planCard()
    }

    private func tileCell(key: String, name: String, symbol: String, colour: Color) -> some View {
        let on = tile == key
        return Button { tile = key } label: {
            VStack(spacing: 2) {
                AppIconView(app: TileCatalog.entry(key)?.app ?? "", symbol: symbol, colour: colour, size: 30)
                Text(name).font(.caption2).foregroundStyle(.primary).lineLimit(1)
            }
            .padding(4)
            .frame(maxWidth: .infinity)
            .background(on ? Theme.wash(colour, scheme) : Color.clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(on ? colour : Color.clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("step-tile-\(key.isEmpty ? "none" : key)")
    }

    private func field<C: View>(symbol: String, colour: Color, @ViewBuilder _ content: () -> C) -> some View {
        HStack(spacing: 8) {
            IconBadge(symbol: symbol, colour: colour)
            content()
        }
        .padding(.horizontal, 0)
    }

    // MARK: actions

    private func retitle(_ name: String) {
        if title.isEmpty || title == autoTitle { title = name }
        autoTitle = name
    }

    private func pick(_ key: String) {
        appKey = key
        if let e = AppCatalog.entry(key) {
            link = e.links.first?.url ?? ""
            tile = e.tile
            retitle(e.name)
        } else if key == "other" {
            retitle(otherName)
        } else {
            link = ""
            retitle("")
        }
    }

    private func built() -> Step {
        var s = original
        let words = title.trimmingCharacters(in: .whitespaces)
        let theApp = entry
        s.app = theApp?.key ?? ""
        switch appKey {
        case "other": s.link = otherLink.trimmingCharacters(in: .whitespaces)
        case "": s.link = ""
        default: s.link = link
        }
        if appKey != initialKey {
            s.symbol = appKey == "other" ? "arrow.up.forward.app.fill" : ""
            s.colour = ""
        }
        let fallback = theApp?.name ?? otherName.trimmingCharacters(in: .whitespaces)
        s.title = !words.isEmpty ? words : (fallback.isEmpty ? "Step" : fallback)
        s.line = line.trimmingCharacters(in: .whitespaces)
        s.must = must
        s.minutes = minutes
        s.tile = tile
        s.repeats = repeats
        return s
    }

    private func same(_ a: Step, _ b: Step) -> Bool {
        a.title == b.title && a.line == b.line && a.app == b.app && a.link == b.link && a.must == b.must
            && a.minutes == b.minutes && a.tile == b.tile && a.symbol == b.symbol && a.colour == b.colour && a.repeats == b.repeats
    }

    private func save() {
        let s = built()
        if wasStored && !exists { askGone = true; return }
        if exists, !same(s, original), store.data.listsUsing(original.id).count > 1 {
            askWhere = true
            return
        }
        store.save(step: s)
        onSaved?(s)
        dismiss()
    }

    private func saveAsNew() {
        let b = built()
        let n = Step(id: newID("step"), title: b.title, line: b.line, app: b.app, link: b.link,
                     must: b.must, minutes: b.minutes, tile: b.tile, symbol: b.symbol, colour: b.colour, repeats: b.repeats)
        store.save(step: n)
        onSavedAsNew?(original.id, n.id)
        dismiss()
    }
}
