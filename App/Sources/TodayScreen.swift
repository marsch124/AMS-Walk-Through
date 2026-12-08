import SwiftUI
import WalkCore

/// The first tab: this morning's or this evening's walk-through.
/// Look 2 (his pick, 8 Dec 2026): ONE big card for the step that is up, in its app's colour.
struct TodayScreen: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var tiles: TileCenter
    @EnvironmentObject private var walk: Walk
    @Environment(\.colorScheme) private var scheme
    @Environment(\.horizontalSizeClass) private var width
    var goToPlan: () -> Void
    var openSettings: () -> Void
    @State private var asksStartOver = false
    /// Counts up twice a minute so a page left open follows the clock (morning → evening at 15:00).
    @State private var beat = 0

    private var now: (day: String, slot: Slot) { walk.now }
    private var isEmpty: Bool { store.data.liveSteps.isEmpty && store.data.liveLists.isEmpty }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.gap) {
                let _ = beat
                header
                if let note = store.storageNotice { NoticeStrip(text: note, colour: Theme.settings) }
                if store.fileState == .looking {
                    Button("Start without waiting") { store.startWithoutWaiting() }
                        .buttonStyle(.bordered).tint(Theme.settings).controlSize(.small)
                        .accessibilityIdentifier("today-start-without-waiting")
                }
                if store.fileState == .damaged {
                    Button("Carry on with this device") { store.keepThisDevice() }
                        .buttonStyle(.bordered).tint(Theme.settings).controlSize(.small)
                        .accessibilityIdentifier("today-keep-this-device")
                }
                if let p = store.saveProblem { NoticeStrip(text: "Not saved: \(p)", colour: Theme.warn).accessibilityIdentifier("today-save-problem") }
                if let p = walk.problem { NoticeStrip(text: p, colour: Theme.warn).accessibilityIdentifier("today-problem") }
                if isEmpty { welcome }
                else if let run = walk.run { if run.isFinished { finished(run) } else { running(run) } }
                else if let list = walk.plannedList { startCard(list) }
                else { nothingPlanned }
            }
            .padding(Theme.edge)
            .frame(maxWidth: width == .regular ? 980 : .infinity)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.page(scheme))
        .accessibilityIdentifier("today-screen")
        .onReceive(Timer.publish(every: 30, on: .main, in: .common).autoconnect()) { _ in beat += 1 }
        .confirmationDialog("Start this walk-through over?", isPresented: $asksStartOver, titleVisibility: .visible) {
            Button("Start over", role: .destructive) { walk.startOver() }
            Button("Keep going", role: .cancel) {}
        } message: { Text("The ticks of this \(now.slot.part.lower) are taken away.") }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: now.slot.part.symbol).font(.title3.weight(.bold)).foregroundStyle(Theme.ink(Theme.today, scheme))
            Text(now.slot.name).font(.title2.weight(.heavy)).accessibilityIdentifier("today-title")
            Spacer()
            GearButton(action: openSettings)
        }
    }

    // MARK: Welcome (nothing set up yet)

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                IconBadge(symbol: "figure.walk", colour: Theme.today, size: 44)
                Text("Welcome to Walk Through").font(.title3.weight(.bold))
            }
            Text("One press takes you through your apps, one by one, every morning and every evening.")
            Text("Start with example lists and change them, or build your own from nothing.").foregroundStyle(.secondary)
            // The examples carry the oldest possible stamps: anything already changed on another device wins over them.
            Button("Start with examples") { store.update { $0 = WalkData.merged($0, WalkData.examples(now: Date(timeIntervalSince1970: 1))) } }
                .buttonStyle(MainButtonStyle(colour: Theme.today)).accessibilityIdentifier("welcome-examples")
                .disabled(store.fileState != .ready).opacity(store.fileState != .ready ? 0.5 : 1)
            Button("Start empty") { goToPlan() }
                .buttonStyle(MainButtonStyle(colour: Theme.plan)).accessibilityIdentifier("welcome-empty")
        }
        .padding(12)
        .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }

    // MARK: Before the start

    private func startCard(_ list: WalkList) -> some View {
        let steps = store.data.steps(of: list), must = steps.filter(\.must)
        return VStack(spacing: Theme.gap) {
            VStack(spacing: 8) {
                Text(list.name).font(.largeTitle.weight(.heavy)).multilineTextAlignment(.center)
                Text("\(Words.steps(steps.count)) \u{00B7} about \(store.data.minutes(of: list)) min").font(.title3)
                Button { walk.start(list, short: false) } label: {
                    Label("Start", systemImage: "play.fill").font(.title3.weight(.bold)).foregroundStyle(Theme.today)
                        .frame(maxWidth: .infinity).padding(.vertical, 13)
                        .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }.accessibilityIdentifier("today-start")
                if must.count < steps.count, !must.isEmpty {
                    Button { walk.start(list, short: true) } label: {
                        Label("Short version \u{00B7} \(Words.steps(must.count)) \u{00B7} \(store.data.minutes(of: list, short: true)) min", systemImage: "hare.fill")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity).padding(.vertical, 9)
                            .background(.white.opacity(0.22), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }.accessibilityIdentifier("today-short")
                }
            }
            .foregroundStyle(.white)
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(Theme.today, in: RoundedRectangle(cornerRadius: 24, style: .continuous))

            ForEach(steps) { s in StepRow(step: s, title: s.title, line: s.line, reading: tiles.reading(s.tile), state: .open) }
            otherLists(except: list.id)
        }
    }

    private var nothingPlanned: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                IconBadge(symbol: now.slot.part.symbol, colour: Theme.today, size: 44)
                Text("Nothing planned for \(now.slot.name).").font(.headline)
            }
            Button("Pick a list in Plan") { goToPlan() }.buttonStyle(MainButtonStyle(colour: Theme.plan)).accessibilityIdentifier("today-pick")
            otherLists(except: nil)
        }
        .padding(12)
        .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }

    /// Walk a list other than the planned one, just this once.
    @ViewBuilder private func otherLists(except id: String?) -> some View {
        let lists = store.data.liveLists.filter { $0.id != id && !store.data.steps(of: $0).isEmpty }
        if !lists.isEmpty {
            Menu {
                ForEach(lists) { l in Button(l.name) { walk.start(l, short: false) } }
            } label: {
                Label("Walk another list now", systemImage: "arrow.triangle.branch").font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink(Theme.today, scheme)).frame(maxWidth: .infinity).padding(.vertical, 8)
                    .background(Theme.wash(Theme.today, scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }.accessibilityIdentifier("today-other-list")
        }
    }

    // MARK: Running

    @ViewBuilder private func running(_ run: Run) -> some View {
        ProgressSegments(results: run.record.results, colourOf: colour(of:))
        if let j = walk.justTicked, run.record.results.first(where: { $0.stepID == j.stepID })?.state.isTicked == true {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill").font(.title3).foregroundStyle(Theme.done)
                Text("\(j.title) ticked").font(.subheadline.weight(.semibold))
                Spacer()
                Button("Not done") { walk.notDone(j) }.font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(Theme.done, scheme))
                    .accessibilityIdentifier("run-not-done")
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(Theme.wash(Theme.done, scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        if let current = run.current {
            if width == .regular {
                HStack(alignment: .top, spacing: 10) {
                    bigCard(current, run).frame(maxWidth: 560)
                    VStack(spacing: Theme.gap) { allSteps(run) }.frame(maxWidth: 400)
                }
            } else {
                bigCard(current, run)
                if let next = run.next { nextCard(next) }
            }
        }
        Button("Start over") { asksStartOver = true }.font(.footnote.weight(.semibold)).foregroundStyle(.secondary).padding(.top, 4)
            .accessibilityIdentifier("run-start-over")
    }

    private func step(_ r: StepResult) -> Step? { store.data.step(r.stepID) }
    private func colour(of r: StepResult) -> Color {
        if let s = step(r) { return s.shownColour }
        return Color(hex: AppCatalog.entry(r.app)?.hex ?? AppCatalog.plainHex)
    }
    private func symbol(of r: StepResult) -> String { step(r)?.shownSymbol ?? AppCatalog.entry(r.app)?.symbol ?? AppCatalog.plainSymbol }

    private func bigCard(_ r: StepResult, _ run: Run) -> some View {
        let s = step(r), c = colour(of: r), reading = tiles.reading(s?.tile ?? "")
        let hasLink = !(s?.link.isEmpty ?? true)
        return VStack(spacing: 8) {
            Text("Step \(run.place) of \(run.total) \u{00B7} \(run.record.listName)").font(.footnote.weight(.semibold)).opacity(0.92)
                .accessibilityIdentifier("run-place")
            Image(systemName: symbol(of: r)).font(.system(size: 42, weight: .semibold))
                .frame(width: 88, height: 88).background(.white.opacity(0.22), in: Circle()).accessibilityHidden(true)
            Text(r.title).font(.largeTitle.weight(.heavy)).multilineTextAlignment(.center).minimumScaleFactor(0.6).lineLimit(2)
                .accessibilityIdentifier("run-title")
            if let line = s?.line, !line.isEmpty { Text(line).font(.title3).multilineTextAlignment(.center) }
            if reading.hasFigures { StepTilePanel(reading: reading).padding(.top, 4) }
            Spacer(minLength: 10)
            Button { walk.open(r) } label: {
                Text(s?.openWords ?? "Done").font(.title3.weight(.bold)).foregroundStyle(c)
                    .frame(maxWidth: .infinity).padding(.vertical, 13)
                    .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }.accessibilityIdentifier("run-open")
            HStack {
                Button { walk.skip(r) } label: { Label("Skip", systemImage: "arrow.right.circle.fill") }.accessibilityIdentifier("run-skip")
                Spacer()
                if hasLink { Button { walk.done(r) } label: { Label("Done", systemImage: "checkmark") }.accessibilityIdentifier("run-done") }
            }
            .font(.subheadline.weight(.bold)).padding(.horizontal, 4).padding(.top, 2)
        }
        .foregroundStyle(.white)
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 440)
        .background(c, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private func nextCard(_ r: StepResult) -> some View {
        let s = step(r)
        return StepRow(step: s, title: "Next \u{00B7} " + r.title, line: s?.line ?? "", reading: tiles.reading(s?.tile ?? ""), state: .open,
                       symbol: symbol(of: r), colour: colour(of: r))
    }

    /// Every step with its state — beside the big card on the iPad, and on the finished page.
    @ViewBuilder private func allSteps(_ run: Run, canTakeBack: Bool = false) -> some View {
        ForEach(run.record.results) { r in
            let s = step(r)
            StepRow(step: s, title: r.title, line: s?.line ?? "", reading: tiles.reading(s?.tile ?? ""), state: r.state,
                    isCurrent: run.current?.stepID == r.stepID, symbol: symbol(of: r), colour: colour(of: r),
                    takeBack: canTakeBack && r.state != .open ? { walk.notDone(r) } : nil)
        }
    }

    // MARK: Finished

    @ViewBuilder private func finished(_ run: Run) -> some View {
        let rec = run.record
        VStack(spacing: 6) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 54)).foregroundStyle(.white)
            Text(rec.part == .morning ? "Done for this morning" : "Done for tonight").font(.title.weight(.heavy))
                .accessibilityIdentifier("finished-title")
            Text(rec.skipped == 0 ? "\(rec.ticked) of \(rec.results.count) ticked" : "\(rec.ticked) ticked \u{00B7} \(rec.skipped) skipped").font(.title3)
            Text(rec.listName).font(.subheadline).opacity(0.9)
        }
        .foregroundStyle(.white).padding(16).frame(maxWidth: .infinity)
        .background(Theme.done, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        allSteps(run, canTakeBack: true)
        upNext
        Button("Start over") { asksStartOver = true }.font(.footnote.weight(.semibold)).foregroundStyle(.secondary).padding(.top, 4)
    }

    @ViewBuilder private var upNext: some View {
        let n = WeekClock.next(day: now.day, slot: now.slot)
        if let list = store.data.list(store.data.week.listID(n.slot)) {
            HStack(spacing: 10) {
                IconBadge(symbol: n.slot.part.symbol, colour: Theme.plan)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Up next \u{00B7} \(n.slot.name)").font(.caption.weight(.bold)).foregroundStyle(Theme.ink(Theme.plan, scheme))
                    Text("\(list.name) \u{00B7} \(Words.clock(store.data.week.time(n.slot)))").font(.subheadline.weight(.semibold))
                }
                Spacer()
            }
            .padding(8)
            .background(Theme.wash(Theme.plan, scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
        }
    }
}

// MARK: - Shared pieces

/// One step as a row: a large badge in its colour, title, line, and its tile's figure at the right.
struct StepRow: View {
    var step: Step?
    var title: String
    var line: String
    var reading: TileReading
    var state: StepState
    var isCurrent = false
    var symbol: String?
    var colour: Color?
    var takeBack: (() -> Void)?
    @Environment(\.colorScheme) private var scheme

    private var c: Color { colour ?? step?.shownColour ?? Color(hex: AppCatalog.plainHex) }
    var body: some View {
        HStack(spacing: 8) {
            ZStack(alignment: .bottomTrailing) {
                IconBadge(symbol: symbol ?? step?.shownSymbol ?? AppCatalog.plainSymbol, colour: state == .skipped ? Theme.skipped : c)
                if state.isTicked {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 17)).foregroundStyle(.white, Theme.done).offset(x: 5, y: 5)
                } else if state == .skipped {
                    Image(systemName: "arrow.right.circle.fill").font(.system(size: 17)).foregroundStyle(.white, Theme.skipped).offset(x: 5, y: 5)
                }
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.subheadline.weight(.bold)).lineLimit(1)
                Text(state == .selfDone ? "ticked by itself" : state == .skipped ? "skipped" : line)
                    .font(.footnote).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            if let takeBack {
                Button("Not done", action: takeBack).font(.footnote.weight(.bold)).foregroundStyle(Theme.ink(c, scheme))
            } else if reading.hasFigures {
                VStack(alignment: .trailing, spacing: 3) {
                    Text(reading.figure).font(.footnote.weight(.bold)).foregroundStyle(Theme.ink(c, scheme)).lineLimit(1)
                    TileGraphicView(graphic: reading.graphic, colour: c, track: c.opacity(0.25)).frame(width: 64)
                }
            }
        }
        .padding(.horizontal, 8).padding(.vertical, 6)
        .background(Theme.wash(c, scheme), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay { if isCurrent { RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(c, lineWidth: 2) } }
        .accessibilityElement(children: .combine)
    }
}

/// One short bar per step: green = ticked, grey = skipped, the step's colour = up now, faint = still to come.
struct ProgressSegments: View {
    var results: [StepResult]
    var colourOf: (StepResult) -> Color
    var body: some View {
        let current = results.first { $0.state == .open }?.stepID
        HStack(spacing: 4) {
            ForEach(results) { r in
                Capsule().fill(r.state.isTicked ? Theme.done : r.state == .skipped ? Theme.skipped : r.stepID == current ? colourOf(r) : Color.secondary.opacity(0.25))
                    .frame(height: 7)
            }
        }
        .accessibilityElement().accessibilityLabel("\(results.filter { $0.state != .open }.count) of \(results.count) steps behind you")
    }
}

struct NoticeStrip: View {
    var text: String
    var colour: Color
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle.fill").foregroundStyle(colour)
            Text(text).font(.footnote).frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(8)
        .background(Theme.wash(colour, scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct GearButton: View {
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "gearshape.fill").font(.body.weight(.semibold)).foregroundStyle(.white)
                .frame(width: 34, height: 34).background(Theme.settings, in: Circle())
        }
        .accessibilityLabel("Settings").accessibilityIdentifier("settings-button")
    }
}
