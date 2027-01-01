import SwiftUI
import WalkCore
import UniformTypeIdentifiers

/// The Board: his tiles, three across (look 4, his pick 8 Dec 2026). Tap = open the app, touch and hold = menu with Course (0.3), hold and move = drag to arrange.
struct BoardScreen: View {
    /// 0.6: the progress card's button goes to Today.
    var goToToday: () -> Void = {}
    /// 0.6 review: a tile that needs a permission goes to Settings.
    var goToSettings: () -> Void = {}
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var tiles: TileCenter
    @EnvironmentObject private var walk: Walk
    @Environment(\.colorScheme) private var scheme
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.scenePhase) private var phase
    /// 0.6: the tile whose card is open (tap on a tile with figures).
    @State private var detail: TileEntry?
    /// 0.6 re-review: the tiles are looked at again each minute, so a dose due at 08:00 lights up at 08:00.
    @State private var minute = AppClock.now
    @State private var order: [String] = []
    @State private var dragging: String?
    @State private var choosing = false
    @State private var note: String?
    /// Which Board is shown: the morning or the evening one (0.2). Starts with the part of the day on Today.
    @State private var part: PartOfDay?

    private var shownPart: PartOfDay { part ?? walk.now.slot.part }
    /// Three columns on the iPhone, six on a wide screen (0.4: by the real width, so the iPad always gets six).
    @State private var wideEnough = false
    private var perRow: Int { wideEnough ? 6 : 3 }
    private var board: BoardPlan { store.data.board }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.gap) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "square.grid.3x3.fill").font(.title3.weight(.bold)).foregroundStyle(Theme.ink(Theme.board, scheme))
                    Text("Board").font(.title2.weight(.heavy))
                    if let u = tiles.updated {
                        Text("Updated \(u.formatted(date: .omitted, time: .shortened))").font(.caption).foregroundStyle(.secondary)
                            .accessibilityIdentifier("board-updated")
                    }
                    Spacer()
                    Button { choosing = true } label: {
                        Label("Tiles", systemImage: "checklist").font(.subheadline.weight(.bold)).foregroundStyle(.white)
                            .padding(.horizontal, 10).frame(height: 34).background(Theme.board, in: Capsule())
                    }.accessibilityIdentifier("board-choose")
                }
                Picker("Board", selection: Binding(get: { shownPart }, set: { saveOrder(); part = $0; order = board.tiles($0) })) {
                    ForEach(PartOfDay.allCases) { p in Label(p.word, systemImage: p.symbol).tag(p) }
                }
                .pickerStyle(.segmented).accessibilityIdentifier("board-part")
                .padding(3).background(Theme.soft(shownPart, scheme), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                if let note { NoticeStrip(text: note, colour: Theme.warn) }
                nowStrip
                progress
                if shownPart == .evening { glance }
                VStack(spacing: Theme.gap) {
                    ForEach(TileSize.rows(shownOrder, size: board.size, perRow: perRow), id: \.self) { row in
                        SpanRow(perRow: perRow, spans: row.map { span($0) }, gap: Theme.gap) {
                            ForEach(row, id: \.self) { key in if let t = TileCatalog.entry(key) { tile(t) } }
                        }
                    }
                }
                Text("Tap a tile for its details; a tile that says Open opens its app. \"Needs you\" tiles come first. Touch and hold for its course. Touch, hold and move to drag it to another place.")
                    .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("board-hint")
            }
            .padding(Theme.edge)
            .onGeometryChange(for: Bool.self) { $0.size.width >= 600 } action: { wideEnough = $0 }
        }
        // A tile let go beside the tiles ends the drag too, so nothing stays faded and the order is kept.
        .onDrop(of: [UTType.text], isTargeted: nil) { _ in saveOrder(); return true }
        .onDisappear { saveOrder() }
        .background(Theme.page(scheme))
        .accessibilityIdentifier("board-screen")
        .onAppear {
            order = board.tiles(shownPart)
            addNewTiles()
        }
        .onChange(of: store.fileState) { _, _ in addNewTiles() }
        .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { minute = Store.isDemo || Store.isUITesting ? AppClock.now : $0 }
        .onChange(of: phase) { _, p in if p == .active { Task { await tiles.refresh(part: walk.now.slot.part, day: walk.now.day) } } }
        .sheet(item: $detail) { t in TileDetail(entry: t, reading: tiles.reading(t.key), open: { detail = nil; open(t) }) }
        .onChange(of: store.data.board) { _, new in if dragging == nil { order = new.tiles(shownPart) } }
        .sheet(isPresented: $choosing) {
            TileChooser(part: shownPart, chosen: board.tiles(shownPart), sizes: board.sizes) { new, sizes in
                let p = shownPart
                store.setBoard { $0.set(p, new); $0.sizes = sizes }; order = new
            }
        }
        .task { await tiles.refresh(part: walk.now.slot.part, day: walk.now.day) }
    }

    /// 0.6: the new tiles go once at the end of both Boards he already had (he can hide them in Tiles). Only once
    /// the shared file has answered and only on a Board he saved himself — a default Board already holds every tile,
    /// and a fresh device must not stamp a Board that would win over his real one.
    private func addNewTiles() {
        guard store.sharedLoaded, store.fileState == .ready, board.modifiedAt > Date(timeIntervalSince1970: 0) else { return }
        if board.adding(TileCatalog.new06) != board { store.setBoard { $0 = $0.adding(TileCatalog.new06) } }
    }

    /// 0.6: "Needs you" tiles first (his order is kept inside each group and is never saved changed). While dragging, his own order.
    private var shownOrder: [String] {
        dragging != nil ? order : BoardOrder.shown(order) { tiles.reading($0, at: minute).needsYou }
    }

    /// 0.6: the Now strip — what happens next today, worked out again every minute.
    @ViewBuilder private var nowStrip: some View {
        TimelineView(.everyMinute) { ctx in
            let items = NowStrip.items(now: Store.isDemo || Store.isUITesting ? AppClock.now : ctx.date, events: tiles.nowEvents,
                                       wetHours: tiles.nowWet, snow: tiles.nowSnow, sun: tiles.nowSun)
            if !items.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    Label("Now", systemImage: "clock.fill").font(.caption.weight(.bold)).foregroundStyle(Theme.ink(Theme.board, scheme))
                    ForEach(items) { i in
                        HStack(spacing: 7) {
                            IconBadge(symbol: Self.symbol(i.kind), colour: Self.colour(i.kind), size: 22)
                            Text(i.text).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                        }
                    }
                }
                .padding(Theme.edge)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.wash(Theme.board, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("board-now")
            }
        }
    }
    private static func symbol(_ k: NowItem.Kind) -> String {
        switch k { case .event: "calendar"; case .rain: "cloud.rain.fill"; case .snow: "cloud.snow.fill"; case .dry: "sun.max.fill"; case .sun: "sun.horizon.fill" }
    }
    private static func colour(_ k: NowItem.Kind) -> Color {
        Color(hex: k == .event ? (AppCatalog.entry("calendar")?.hex ?? "E0453A") : (AppCatalog.entry("weather")?.hex ?? "4A9BE8"))
    }

    /// 0.6: how far this part's walk-through is, with a button to Today.
    @ViewBuilder private var progress: some View {
        if shownPart == walk.now.slot.part, walk.away == nil, let list = walk.plannedList {
            let p = walk.run.map { WalkProgress(run: $0) }
            let colour = Theme.strong(shownPart)
            HStack(spacing: 10) {
                ZStack {
                    Circle().stroke(colour.opacity(0.25), lineWidth: 5)
                    Circle().trim(from: 0, to: p?.share ?? 0).stroke(colour, style: StrokeStyle(lineWidth: 5, lineCap: .round)).rotationEffect(.degrees(-90))
                    Image(systemName: shownPart.symbol).font(.caption.weight(.bold)).foregroundStyle(Theme.ink(colour, scheme))
                }.frame(width: 36, height: 36)
                VStack(alignment: .leading, spacing: 0) {
                    Text(list.name).font(.subheadline.weight(.bold)).lineLimit(1)
                    Text(p?.words ?? "Not started yet").font(.footnote).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer(minLength: 4)
                if p?.finished != true {
                    Button(action: goToToday) {
                        Text(p == nil ? "Start" : "Go on").font(.subheadline.weight(.bold))
                            .foregroundStyle(shownPart == .morning ? Color(hex: "3A2A00") : .white)
                            .padding(.horizontal, 14).frame(height: 34).background(colour, in: Capsule())
                    }.accessibilityIdentifier("board-progress-go")
                }
            }
            .padding(Theme.edge)
            .background(Theme.soft(shownPart, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .accessibilityIdentifier("board-progress")
        }
    }

    private func span(_ key: String) -> Int { min(perRow, board.size(key).columns * perRow / 3) }

    /// One tile, spread over its columns.
    private func tile(_ t: TileEntry) -> some View {
        let size = board.size(t.key)
        return BoardTile(entry: t, reading: tiles.reading(t.key, at: minute), size: size, needsPermission: tiles.needsPermission(t.key))
            .opacity(dragging == t.key ? 0.45 : 1)
            .contentShape(RoundedRectangle(cornerRadius: 15))
            // 0.6: a tile with figures opens its card; one that says "Open" opens its app.
            .onTapGesture {
                if tiles.reading(t.key).hasFigures { detail = t } else if tiles.needsPermission(t.key) { goToSettings() } else { open(t) }
            }
            // Touch and hold without moving: Course + Open (0.3, his pick 1). Holding and moving still drags.
            .contextMenu {
                if let c = AppCatalog.entry(t.app)?.course, let url = URL(string: c) {
                    Button { UIApplication.shared.open(url) } label: { Label("Course: learn \(AppCatalog.entry(t.app)?.name ?? t.name)", systemImage: "graduationcap.fill") }
                        .accessibilityIdentifier("tile-course-\(t.key)")
                }
                Button { open(t) } label: { Label("Open", systemImage: "arrow.up.right.square") }
            }
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("tile-\(t.key)")
            .onDrag { dragging = t.key; return NSItemProvider(object: t.key as NSString) }
            .onDrop(of: [UTType.text], delegate: TileDrop(key: t.key, order: $order, dragging: $dragging, done: saveOrder))
    }

    /// "Today at a glance" (0.2): the first event, the weather and last night's sleep in one wide card.
    @ViewBuilder private var glance: some View {
        // Only his own figures: invented ("Demo") ones never reach this card.
        let real = { (k: String) -> TileReading in let r = tiles.reading(k); return r.demo ? .empty : r }
        let c = real("calendar"), w = real("weather"), z = real("sleep")
        if c.hasFigures || w.hasFigures || z.hasFigures {
            VStack(alignment: .leading, spacing: 4) {
                Label(shownPart == .evening ? "Tomorrow at a glance" : "Today at a glance", systemImage: "sun.horizon.fill")
                    .font(.caption.weight(.bold)).foregroundStyle(Theme.ink(Theme.board, scheme))
                HStack(alignment: .top, spacing: 10) {
                    if c.hasFigures { glanceItem("calendar", c.line.isEmpty ? c.figure : c.line, Color(hex: AppCatalog.entry("calendar")?.hex ?? "E0453A")) }
                    if w.hasFigures { glanceItem("cloud.sun.fill", w.figure + " \u{00B7} " + w.line, Color(hex: AppCatalog.entry("weather")?.hex ?? "4A9BE8")) }
                    if z.hasFigures { glanceItem("bed.double.fill", z.figure + " slept", Color(hex: AppCatalog.entry("morning")?.hex ?? "E58A2E")) }
                }
            }
            .padding(Theme.edge)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.wash(Theme.board, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("board-glance")
        }
    }
    private func glanceItem(_ symbol: String, _ text: String, _ colour: Color) -> some View {
        HStack(alignment: .top, spacing: 5) {
            IconBadge(symbol: symbol, colour: colour, size: 26)
            Text(text).font(.footnote.weight(.semibold)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func saveOrder() {
        dragging = nil
        let p = shownPart
        if order != board.tiles(p) { store.setBoard { $0.set(p, order) } }
    }

    private func open(_ t: TileEntry) {
        note = nil
        // The right page: the page a step with this tile opens, else the app's usual page (0.2).
        let stepLink = store.data.liveSteps.first { $0.tile == t.key && !$0.link.isEmpty }?.link
        guard let app = AppCatalog.entry(t.app), let first = stepLink ?? app.links.first?.url,
              case let address = AppCatalog.calendarLink(first, fantastical: CalendarChoice.fantastical, evening: shownPart == .evening), let url = URL(string: address) else {
            note = "\(t.name) cannot be opened from here yet."; return
        }
        LinkOpener.open(url) { ok in
            if !ok { Task { @MainActor in note = "\(app.name) did not open. It may not be on this device, or it has no link yet." } }
        }
    }
}

/// Dragging one tile over another moves it there at once; letting go saves the order.
private struct TileDrop: DropDelegate {
    let key: String
    @Binding var order: [String]
    @Binding var dragging: String?
    var done: () -> Void
    func dropEntered(info: DropInfo) {
        guard let d = dragging, d != key, let from = order.firstIndex(of: d), let to = order.firstIndex(of: key) else { return }
        withAnimation(.snappy) { order.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to) }
    }
    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }
    func performDrop(info: DropInfo) -> Bool { done(); return true }
}

/// Which tiles are on the Board, and in which order (drag the rows).
private struct TileChooser: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    var part: PartOfDay
    @State var chosen: [String]
    @State var sizes: [String: String]
    var save: ([String], [String: String]) -> Void

    @State private var typed = ""
    private var searching: Bool { !PickSearch.fold(typed).isEmpty }
    private var shown: [TileEntry] { (searching ? GridPick.kept(typed, of: chosen) : chosen).compactMap { TileCatalog.entry($0) } }
    private var hidden: [TileEntry] {
        let keys = TileCatalog.all.map(\.key).filter { !chosen.contains($0) }
        return (searching ? GridPick.kept(typed, of: keys) : keys).compactMap { TileCatalog.entry($0) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    GridSearch(text: $typed, prompt: "Search tiles", id: "tiles-search")
                        .listRowInsets(EdgeInsets(top: 3, leading: 10, bottom: 3, trailing: 10))
                }
                if !searching || !shown.isEmpty {
                    Section {
                        ForEach(shown) { t in
                            row(t, on: true)
                        }
                        // No dragging while the search hides some rows: the places would not be the real ones.
                        .onMove(perform: searching ? nil : { chosen.move(fromOffsets: $0, toOffset: $1) })
                    } header: { Text("On the \(part.lower) Board") } footer: { Text("Touch and hold a row, then drag it up or down. Small, Wide or Large sets how much room the tile takes.") }
                }
                if !hidden.isEmpty {
                    Section("Not shown") { ForEach(hidden) { t in row(t, on: false) } }
                }
                if searching, shown.isEmpty, hidden.isEmpty {
                    Text("No tile has \u{201C}\(typed)\u{201D} in its name.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .listStyle(.insetGrouped)
            .environment(\.defaultMinListRowHeight, 40)
            .navigationTitle("\(part.word) tiles").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("tiles-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save(chosen, sizes); dismiss() }.fontWeight(.bold).accessibilityIdentifier("tiles-save") }
            }
        }
    }

    private func row(_ t: TileEntry, on: Bool) -> some View {
        Button {
            if on { chosen.removeAll { $0 == t.key } } else { chosen.append(t.key) }
        } label: {
            HStack(spacing: 10) {
                AppIconView(app: t.app, symbol: t.symbol, colour: t.colour, size: 32)
                VStack(alignment: .leading, spacing: 0) {
                    Text(t.name).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                    Text(t.source == .phone ? "figures from this \(Device.name)" : "opens the app \u{00B7} figures come later")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if on {
                    Menu {
                        Picker("Size", selection: Binding(get: { sizes[t.key] ?? TileSize.small.rawValue }, set: { sizes[t.key] = $0 })) {
                            ForEach(TileSize.allCases) { z in Text(z.words).tag(z.rawValue) }
                        }
                    } label: {
                        Text(TileSize(rawValue: sizes[t.key] ?? "")?.words ?? "Small").font(.footnote.weight(.bold))
                            .foregroundStyle(Theme.ink(Theme.board, scheme))
                            .padding(.horizontal, 7).padding(.vertical, 3).background(Theme.wash(Theme.board, scheme), in: Capsule())
                    }.accessibilityIdentifier("tiles-size-\(t.key)")
                }
                Label(on ? "Shown" : "Show", systemImage: on ? "eye.fill" : "eye.slash")
                    .font(.footnote.weight(.bold)).foregroundStyle(Theme.ink(on ? Theme.board : Theme.plan, scheme))
            }
        }
        .listRowInsets(EdgeInsets(top: 3, leading: 10, bottom: 3, trailing: 10))
        .accessibilityIdentifier("tiles-row-\(t.key)")
    }
}


/// A row of tiles where each takes `spans[i]` of `perRow` equal columns (0.2: small, wide, large tiles).
struct SpanRow: Layout {
    var perRow: Int
    var spans: [Int]
    var gap: CGFloat
    private func unit(_ width: CGFloat) -> CGFloat { max(0, (width - gap * CGFloat(perRow - 1)) / CGFloat(perRow)) }
    private func w(_ i: Int, _ width: CGFloat) -> CGFloat { let n = CGFloat(i < spans.count ? spans[i] : 1); return unit(width) * n + gap * (n - 1) }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 360
        let h = subviews.enumerated().map { $1.sizeThatFits(ProposedViewSize(width: w($0, width), height: nil)).height }.max() ?? 0
        return CGSize(width: width, height: h)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for (i, v) in subviews.enumerated() {
            let width = w(i, bounds.width)
            v.place(at: CGPoint(x: x, y: bounds.minY), proposal: ProposedViewSize(width: width, height: bounds.height))
            x += width + gap
        }
    }
}
