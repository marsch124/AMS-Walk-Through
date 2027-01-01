import SwiftUI
import WalkCore

// 0.6.8: the search above the long grids. The matching is the one of the shared list (SearchPick):
// capitals and accents do not matter, names that begin with what was typed come first.

enum GridPick {
    /// The cells of the app grid: "" = no app, "other" = another app. "Another app" stays whatever is typed.
    static func apps(_ typed: String) -> [String] {
        let all = [PickItem(id: "", name: "No app, just a tick", pinned: true)] + AppCatalog.all.map { PickItem(id: $0.key, name: $0.name) }
        return PickSearch.hits(typed, in: all).map(\.id) + ["other"]
    }
    /// The cells of a step's tile grid: "" = none.
    static func tiles(_ typed: String) -> [String] {
        let all = [PickItem(id: "", name: "None", pinned: true)] + TileCatalog.all.map(item)
        return PickSearch.hits(typed, in: all).map(\.id)
    }
    /// The Board's tile sheet: which of these keys stay, in the order they had.
    static func kept(_ typed: String, of keys: [String]) -> [String] {
        let hit = Set(PickSearch.hits(typed, in: TileCatalog.all.map(item)).map(\.id))
        return keys.filter(hit.contains)
    }
    /// A tile is also found by the name of the app it belongs to.
    private static func item(_ t: TileEntry) -> PickItem<String> { PickItem(id: t.key, name: t.name, detail: AppCatalog.entry(t.app)?.name ?? "") }
}

/// A search field above a grid or a list, with a cross that empties it.
struct GridSearch: View {
    @Binding var text: String
    var prompt = "Search by name"
    let id: String
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
            TextField(prompt, text: $text).textFieldStyle(.seen).autocorrectionDisabled().accessibilityIdentifier(id)
                // Return here never saves the page, and Escape first empties the search.
                .onSubmit {}.submitScope()
                .onKeyPress(.escape) { if text.isEmpty { return .ignored }; text = ""; return .handled }
            if !text.isEmpty {
                Button { text = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary).contentShape(Rectangle()) }
                    .buttonStyle(.borderless).accessibilityLabel("Clear").accessibilityIdentifier(id + "-clear")
            }
        }
    }
}
