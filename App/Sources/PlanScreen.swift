import SwiftUI
import WalkCore

/// The Plan part: the week, the lists, the step library.
/// iPhone: one stack of pages. iPad: week | open list | step library, all visible at once.
struct PlanScreen: View {
    private enum Route: Hashable { case list(String), library }

    @EnvironmentObject private var store: Store
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.colorScheme) private var scheme
    @State private var path: [Route] = []
    @State private var selected: String?
    @State private var draftIDs: [String] = []
    @State private var incoming: [String] = []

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
                case .list(let id): ListEditor(listID: id, onOpenList: { open($0) })
                case .library: StepLibrary()
                }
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
                    if let id = selected, store.data.list(id) != nil {
                        ListEditor(listID: id, embedded: true, draftIDs: $draftIDs, incoming: $incoming,
                                   onOpenList: { open($0) }, onRemoved: { selected = nil })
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
    }

    // MARK: shared pieces

    private var weekSection: some View {
        VStack(spacing: 4) {
            PartHeading(text: "Week", colour: Theme.plan).lineLimit(1)
            WeekGridView(selectedListID: selected, onOpenList: { open($0) })
                .planCard()
        }
    }

    private var listsSection: some View {
        VStack(spacing: 4) {
            HStack {
                PartHeading(text: "Lists", colour: Theme.plan).lineLimit(1)
                Button { newList() } label: { Label("New list", systemImage: "plus").font(.subheadline.weight(.semibold)) }
                    .buttonStyle(.borderedProminent).tint(Theme.plan).controlSize(.small)
                    .accessibilityIdentifier("plan-new-list")
            }
            ForEach(store.data.liveLists.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }) { l in
                if sizeClass == .regular {
                    Button { selected = l.id } label: { listRow(l) }
                        .buttonStyle(.plain).accessibilityIdentifier("plan-list-\(l.id)")
                } else {
                    NavigationLink(value: Route.list(l.id)) { listRow(l) }
                        .buttonStyle(.plain).accessibilityIdentifier("plan-list-\(l.id)")
                }
            }
        }
    }

    private func listRow(_ l: WalkList) -> some View {
        let c = ListPalette.colour(l.id)
        let places = store.data.week.lists.values.filter { $0 == l.id }.count
        let picked = sizeClass == .regular && selected == l.id
        return HStack(spacing: 8) {
            IconBadge(symbol: l.part.symbol, colour: c)
            VStack(alignment: .leading, spacing: 0) {
                Text(l.name.isEmpty ? "Untitled list" : l.name)
                    .font(.subheadline.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
                Text("\(Words.steps(store.data.steps(of: l).count)) · about \(store.data.minutes(of: l)) min")
                    .font(.footnote).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            Text(places == 0 ? "not used" : (places == 1 ? "1 place" : "\(places) places"))
                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
        .padding(6)
        .background(Theme.wash(c, scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(picked ? c : Color.clear, lineWidth: 2))
    }

    // MARK: actions

    private func open(_ id: String) {
        if sizeClass == .regular { selected = id } else { path.append(.list(id)) }
    }

    private func newList() {
        let l = WalkList(name: "New list", part: .evening)
        store.save(list: l)
        open(l.id)
    }
}
