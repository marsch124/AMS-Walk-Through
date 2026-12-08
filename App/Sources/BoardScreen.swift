import SwiftUI
import WalkCore
import UniformTypeIdentifiers

/// The Board: his tiles, three across (look 4, his pick 8 Dec 2026). Tap = open the app, touch and hold = drag to arrange.
struct BoardScreen: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var tiles: TileCenter
    @EnvironmentObject private var walk: Walk
    @Environment(\.colorScheme) private var scheme
    @Environment(\.horizontalSizeClass) private var width
    var openSettings: () -> Void
    @State private var order: [String] = []
    @State private var dragging: String?
    @State private var choosing = false
    @State private var note: String?

    private var columns: [GridItem] {
        width == .regular ? [GridItem(.adaptive(minimum: 150), spacing: Theme.gap)] : Array(repeating: GridItem(.flexible(), spacing: Theme.gap), count: 3)
    }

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
                    GearButton(action: openSettings)
                }
                if let note { NoticeStrip(text: note, colour: Theme.warn) }
                LazyVGrid(columns: columns, spacing: Theme.gap) {
                    ForEach(order.compactMap { TileCatalog.entry($0) }) { t in
                        BoardTile(entry: t, reading: tiles.reading(t.key))
                            .opacity(dragging == t.key ? 0.45 : 1)
                            .contentShape(RoundedRectangle(cornerRadius: 15))
                            .onTapGesture { open(t) }
                            .accessibilityAddTraits(.isButton)
                            .accessibilityIdentifier("tile-\(t.key)")
                            .onDrag { dragging = t.key; return NSItemProvider(object: t.key as NSString) }
                            .onDrop(of: [UTType.text], delegate: TileDrop(key: t.key, order: $order, dragging: $dragging, done: saveOrder))
                    }
                }
                Text("Tap a tile to open its app. Touch and hold a tile, then drag it to another place.")
                    .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("board-hint")
            }
            .padding(Theme.edge)
        }
        // A tile let go beside the tiles ends the drag too, so nothing stays faded and the order is kept.
        .onDrop(of: [UTType.text], isTargeted: nil) { _ in saveOrder(); return true }
        .onDisappear { saveOrder() }
        .background(Theme.page(scheme))
        .accessibilityIdentifier("board-screen")
        .onAppear { order = store.data.board.tiles }
        .onChange(of: store.data.board.tiles) { _, new in if dragging == nil { order = new } }
        .sheet(isPresented: $choosing) { TileChooser(chosen: store.data.board.tiles) { new in store.setBoard { $0.tiles = new }; order = new } }
        .task { await tiles.refresh(part: walk.now.slot.part, day: walk.now.day) }
    }

    private func saveOrder() {
        dragging = nil
        if order != store.data.board.tiles { store.setBoard { $0.tiles = order } }
    }

    private func open(_ t: TileEntry) {
        note = nil
        guard let app = AppCatalog.entry(t.app), let link = app.links.first, let url = URL(string: link.url) else {
            note = "\(t.name) cannot be opened from here yet."; return
        }
        UIApplication.shared.open(url, options: [:]) { ok in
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
    @State var chosen: [String]
    var save: ([String]) -> Void

    private var hidden: [TileEntry] { TileCatalog.all.filter { !chosen.contains($0.key) } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(chosen.compactMap { TileCatalog.entry($0) }) { t in
                        row(t, on: true)
                    }
                    .onMove { chosen.move(fromOffsets: $0, toOffset: $1) }
                } header: { Text("On the Board") } footer: { Text("Touch and hold a row, then drag it up or down.") }
                if !hidden.isEmpty {
                    Section("Not shown") { ForEach(hidden) { t in row(t, on: false) } }
                }
            }
            .listStyle(.insetGrouped)
            .environment(\.defaultMinListRowHeight, 40)
            .navigationTitle("Tiles").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("tiles-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save(chosen); dismiss() }.fontWeight(.bold).accessibilityIdentifier("tiles-save") }
            }
        }
    }

    private func row(_ t: TileEntry, on: Bool) -> some View {
        Button {
            if on { chosen.removeAll { $0 == t.key } } else { chosen.append(t.key) }
        } label: {
            HStack(spacing: 10) {
                IconBadge(symbol: t.symbol, colour: t.colour, size: 32)
                VStack(alignment: .leading, spacing: 0) {
                    Text(t.name).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                    Text(t.source == .phone ? "figures from this \(Device.name)" : t.source == .web ? "web app \u{00B7} opens only" : "opens the app \u{00B7} figures come later")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Label(on ? "Shown" : "Show", systemImage: on ? "eye.fill" : "eye.slash")
                    .font(.footnote.weight(.bold)).foregroundStyle(Theme.ink(on ? Theme.board : Theme.plan, scheme))
            }
        }
        .listRowInsets(EdgeInsets(top: 3, leading: 10, bottom: 3, trailing: 10))
        .accessibilityIdentifier("tiles-row-\(t.key)")
    }
}
