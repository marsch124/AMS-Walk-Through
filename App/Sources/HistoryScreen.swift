import SwiftUI
import WalkCore

/// The History tab: a month of mornings and evenings, one mark each, and what was skipped most.
/// No counters, no streaks: a missed slot is just one grey mark.
struct HistoryScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @State private var shownMonth = AppClock.now
    @State private var openDay: DayItem?

    private let cal = Calendar.current
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)

    struct DayItem: Identifiable { let id: String }

    private var days: [MonthDay] { History.month(store.data, containing: shownMonth, today: AppClock.now) }
    private var hasHistory: Bool { store.data.runs.contains { !$0.isRemoved } }
    private var canGoForward: Bool { cal.compare(shownMonth, to: AppClock.now, toGranularity: .month) == .orderedAscending }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.gap) {
                    monthCard
                    skippedCard
                }
                .padding(Theme.edge)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .background(Theme.page(scheme))
            .navigationTitle("History")
            .navigationBarTitleDisplayMode(.inline)
        }
        .accessibilityIdentifier("history-screen")
        .sheet(item: $openDay) { item in DaySheet(day: item.id) }
    }

    // MARK: Month

    private func monthName(_ offset: Int, format: String) -> String {
        guard let d = cal.date(byAdding: .month, value: offset, to: shownMonth) else { return "" }
        return Self.format(d, format)
    }
    private static func format(_ d: Date, _ f: String) -> String {
        let df = DateFormatter(); df.locale = Locale(identifier: "en_GB"); df.dateFormat = f
        return df.string(from: d)
    }
    private func step(_ by: Int) {
        if let d = cal.date(byAdding: .month, value: by, to: shownMonth) { shownMonth = d }
    }

    private var monthCard: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                Button { step(-1) } label: { wordButton("\u{2039} " + monthName(-1, format: "LLLL")) }
                    .accessibilityIdentifier("history-prev")
                Spacer(minLength: 0)
                Text(Self.format(shownMonth, "LLLL yyyy")).font(.headline)
                    .foregroundStyle(Theme.ink(Theme.history, scheme)).accessibilityIdentifier("history-month-title")
                Spacer(minLength: 0)
                if canGoForward {
                    Button { step(1) } label: { wordButton(monthName(1, format: "LLLL") + " \u{203A}") }
                        .accessibilityIdentifier("history-next")
                } else {
                    wordButton("January \u{203A}").hidden()
                }
            }
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(Slot.dayShort, id: \.self) { Text($0).font(.caption.weight(.semibold)).foregroundStyle(.secondary) }
                ForEach(0..<leadingBlanks, id: \.self) { _ in Color.clear.frame(height: 1) }
                ForEach(days) { dayCell($0) }
            }
            key
            if !hasHistory {
                Text("Your mornings and evenings will show here.").font(.footnote).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(Theme.edge)
        .background(Theme.wash(Theme.history, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }

    private func wordButton(_ text: String) -> some View {
        Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink(Theme.history, scheme))
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(Theme.history.opacity(scheme == .dark ? 0.25 : 0.12), in: Capsule())
    }

    private var leadingBlanks: Int { (days.first?.weekday ?? 1) - 1 }

    @ViewBuilder private func dayCell(_ d: MonthDay) -> some View {
        let hasRun = store.data.run(day: d.day, part: .morning) != nil || store.data.run(day: d.day, part: .evening) != nil
        let cell = VStack(spacing: 2) {
            Text("\(d.number)").font(.callout).fontWeight(d.isToday ? .bold : .regular)
            HStack(spacing: 3) { MarkView(mark: d.morning); MarkView(mark: d.evening) }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .background(Theme.card(scheme).opacity(0.7), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay { if d.isToday { RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Theme.history, lineWidth: 1) } }
        .contentShape(Rectangle())
        if hasRun {
            Button { openDay = DayItem(id: d.day) } label: { cell }
                .buttonStyle(.plain)
                .accessibilityLabel("\(d.number), morning \(MarkView.words(d.morning)), evening \(MarkView.words(d.evening))")
                .accessibilityIdentifier("history-day-" + d.day)
        } else {
            cell.accessibilityElement(children: .ignore)
                .accessibilityLabel("\(d.number), morning \(MarkView.words(d.morning)), evening \(MarkView.words(d.evening))")
                .accessibilityIdentifier("history-day-" + d.day)
        }
    }

    private var key: some View {
        VStack(spacing: 2) {
            HStack(spacing: 10) {
                keyItem(.full, "all ticked"); keyItem(.part, "some"); keyItem(.skipped, "skipped")
            }
            Text("left = morning \u{00B7} right = evening").font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
    private func keyItem(_ m: DayMark, _ word: String) -> some View {
        HStack(spacing: 3) { MarkView(mark: m); Text(word).font(.caption).foregroundStyle(.secondary) }
    }

    // MARK: Skipped most

    private var skippedCard: some View {
        let list = History.mostSkipped(store.data, today: AppClock.now)
        let c = Color(hex: "D9821F")
        return VStack(alignment: .leading, spacing: 4) {
            PartHeading(text: "Skipped most \u{00B7} last 30 days", colour: Theme.history)
            if list.isEmpty {
                Text("Nothing skipped in the last 30 days.").font(.subheadline).foregroundStyle(.secondary)
            } else {
                ForEach(list) { s in
                    HStack(spacing: 8) {
                        let e = AppCatalog.entry(s.app)
                        IconBadge(symbol: e?.symbol ?? AppCatalog.plainSymbol, colour: Color(hex: e?.hex ?? AppCatalog.plainHex))
                        Text(s.title).font(.body)
                        Spacer(minLength: 4)
                        Text(s.times == 1 ? "1 time" : "\(s.times) times").font(.subheadline).foregroundStyle(Theme.ink(c, scheme))
                    }
                }
            }
        }
        .padding(Theme.edge)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.wash(c, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("history-skipped-card")
    }
}

/// One mark: ONE meaning each, the same everywhere.
private struct MarkView: View {
    var mark: DayMark
    static func words(_ m: DayMark) -> String {
        switch m { case .none: return "nothing"; case .full: return "all ticked"; case .part: return "some ticked"; case .skipped: return "skipped" }
    }
    var body: some View {
        Group {
            switch mark {
            case .full: Image(systemName: "circle.fill").foregroundStyle(Theme.done)
            case .part: Image(systemName: "circle.lefthalf.filled").foregroundStyle(Theme.part)
            case .skipped: Image(systemName: "circle").foregroundStyle(Theme.skipped)
            case .none: Image(systemName: "circle").hidden()
            }
        }
        .font(.system(size: 11, weight: .semibold))
        .frame(width: 12, height: 12)
    }
}

// MARK: - One day

private struct DaySheet: View {
    let day: String
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss

    private var title: String {
        guard let d = Day.date(day) else { return day }
        let df = DateFormatter(); df.locale = Locale(identifier: "en_GB"); df.dateFormat = "EEEE d MMMM"
        return df.string(from: d)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.gap) {
                    ForEach(PartOfDay.allCases) { part in
                        if let run = store.data.run(day: day, part: part) { runCard(run) }
                    }
                }
                .padding(Theme.edge)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .background(Theme.page(scheme))
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("history-day-done")
                }
            }
        }
        .accessibilityIdentifier("history-day-sheet")
        .presentationDetents([.medium, .large])
    }

    private func runCard(_ run: RunRecord) -> some View {
        let c = run.part == .morning ? Theme.board : Theme.today
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                IconBadge(symbol: run.part.symbol, colour: c)
                VStack(alignment: .leading, spacing: 0) {
                    Text(run.listName.isEmpty ? run.part.word : run.listName).font(.headline)
                    Text("\(run.part.word) \u{00B7} started \(clock(run.startedAt))").font(.footnote).foregroundStyle(.secondary)
                }
            }
            ForEach(run.results) { r in stepRow(r) }
        }
        .padding(Theme.edge)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.wash(c, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }

    private func clock(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return Words.clock((c.hour ?? 0) * 60 + (c.minute ?? 0))
    }

    private func stepRow(_ r: StepResult) -> some View {
        let e = AppCatalog.entry(r.app)
        return HStack(spacing: 8) {
            IconBadge(symbol: e?.symbol ?? AppCatalog.plainSymbol, colour: Color(hex: e?.hex ?? AppCatalog.plainHex), size: 30)
            Text(r.title).font(.body)
            Spacer(minLength: 4)
            switch r.state {
            case .done:
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.done).accessibilityLabel("ticked")
            case .selfDone:
                Text("ticked by itself").font(.footnote).foregroundStyle(.secondary)
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.done)
            case .skipped:
                Text("skipped").font(.footnote).foregroundStyle(.secondary)
                Image(systemName: "arrow.right.circle").foregroundStyle(Theme.skipped)
            case .open:
                Text("not reached").font(.footnote).foregroundStyle(.secondary)
                Image(systemName: "circle").foregroundStyle(.secondary)
            }
        }
    }
}
