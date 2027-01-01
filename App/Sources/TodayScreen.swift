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
    @State private var pickingList = false
    @State private var asksStartOver = false
    @State private var noteFor: StepResult?
    @State private var noteText = ""
    /// The step whose Skip was pressed: "Why skip?" is asked before it is skipped (0.4).
    @State private var askSkip: StepResult?
    /// "Add a step for today" (0.4: a page with New step at the top, instead of a menu).
    @State private var addingStep = false
    /// Counts up twice a minute so a page left open follows the clock (morning → evening at 15:00).
    @State private var beat = 0
    /// Both buttons after Done are as wide as the longer word.
    @ScaledMetric(relativeTo: .subheadline) private var stripWidth = 100.0
    @Environment(\.dynamicTypeSize) private var textSize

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
                if let w = walk.linkWarning { NoticeStrip(text: w, colour: Theme.warn).accessibilityIdentifier("today-link-warning") }
                if isEmpty { welcome }
                else if let run = walk.run { if run.isFinished { finished(run) } else { running(run) } }
                else if let away = walk.away { awayCard(away) }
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
        .sensoryFeedback(.success, trigger: walk.autoTicks)
        .alert("Note for \u{201C}\(noteFor?.title ?? "")\u{201D}", isPresented: Binding(get: { noteFor != nil }, set: { if !$0 { noteFor = nil } })) {
            TextField("What I did", text: $noteText).accessibilityIdentifier("note-field")
            Button("Cancel", role: .cancel) { noteFor = nil }
            Button("Save") { if let r = noteFor { walk.setNote(r, noteText) }; noteFor = nil }
        } message: { Text("A few words, kept in History.") }
        .confirmationDialog("Start this walk-through over?", isPresented: $asksStartOver, titleVisibility: .visible) {
            Button("Start over", role: .destructive) { walk.startOver() }
            Button("Keep going", role: .cancel) {}
        } message: { Text("The ticks of this \(now.slot.part.lower) are taken away.") }
        .sheet(item: $askSkip) { r in
            SkipQuestion(result: r, left: walk.run?.record.results.filter { $0.state == .open }.count ?? 1, part: now.slot.part) { reason, all in
                if all { walk.skipRest(reason: reason) } else { walk.skip(r, reason: reason) }
            }
            .presentationDetents([.medium])
        }
        .sheet(isPresented: $addingStep) { AddForTodaySheet().presentationDetents([.medium, .large]) }
    }

    private var part: PartOfDay { now.slot.part }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: now.slot.part.symbol).font(.title3.weight(.bold)).foregroundStyle(Theme.strong(part))
            Text(now.slot.name).font(.title2.weight(.heavy)).accessibilityIdentifier("today-title")
            Spacer()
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
        let steps = store.data.steps(of: list, on: now.day), must = steps.filter(\.must)
        return VStack(spacing: Theme.gap) {
            VStack(spacing: 8) {
                Text(list.name).font(.largeTitle.weight(.heavy)).multilineTextAlignment(.center)
                Text("\(Words.steps(steps.count)) \u{00B7} about \(steps.reduce(0) { $0 + max(0, $1.minutes) }) min").font(.title3)
                if let h = SwedishHolidays.name(day: now.day), store.data.week.holidaysAsSunday {
                    Label("\(h): Sunday's list", systemImage: "flag.fill").font(.subheadline.weight(.semibold)).accessibilityIdentifier("today-holiday")
                }
                HStack(spacing: 4) {
                    ForEach(steps.prefix(8)) { s in s.icon(size: 30) }
                }
                Button { walk.start(list, short: false) } label: {
                    Label("Start", systemImage: "play.fill").font(.title3.weight(.bold)).foregroundStyle(Theme.fill(part, scheme))
                        .frame(maxWidth: .infinity).padding(.vertical, 13)
                        .background(Theme.onFill(part, scheme), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }.accessibilityIdentifier("today-start")
                if must.count < steps.count, !must.isEmpty {
                    Button { walk.start(list, short: true) } label: {
                        Label("Short version \u{00B7} \(Words.steps(must.count)) \u{00B7} \(must.reduce(0) { $0 + max(0, $1.minutes) }) min", systemImage: "hare.fill")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.onFill(part, scheme))
                            .frame(maxWidth: .infinity).padding(.vertical, 9)
                            .background(Theme.onFill(part, scheme).opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }.accessibilityIdentifier("today-short")
                }
            }
            .foregroundStyle(Theme.onFill(part, scheme))
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(Theme.fill(part, scheme), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Theme.strong(part), lineWidth: 2))

            ForEach(steps) { s in StepRow(step: s, title: s.title, line: s.line, reading: tiles.reading(s.tile), state: .open) }
            otherLists(except: list.id)
        }
    }

    private func awayCard(_ a: AwaySpan) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                IconBadge(symbol: "airplane", colour: Theme.plan, size: 44)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Away until \(Self.dayWords(a.to))").font(.headline).accessibilityIdentifier("today-away")
                    Text("No walk-throughs and no reminders. History leaves these days blank.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            Button("Change in Plan") { goToPlan() }.buttonStyle(MainButtonStyle(colour: Theme.plan))
            otherLists(except: nil)
        }
        .padding(12)
        .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: Theme.corner, style: .continuous))
    }

    static func dayWords(_ day: String) -> String {
        guard let d = Day.date(day) else { return day }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_GB"); f.dateFormat = "EEE d MMM"
        return f.string(from: d)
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
            Button { pickingList = true } label: {
                Label("Walk another list now", systemImage: "arrow.triangle.branch").font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink(Theme.today, scheme)).frame(maxWidth: .infinity).padding(.vertical, 8)
                    .background(Theme.wash(Theme.today, scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .searchPick(isPresented: $pickingList, items: lists.map { PickItem(id: $0.id, name: $0.name, detail: $0.part.word) },
                        tint: Theme.today, key: "today-list", afterClose: true) { id in if let l = lists.first(where: { $0.id == id }) { walk.start(l, short: false) } }
            .accessibilityIdentifier("today-other-list")
        }
    }

    // MARK: Running

    @ViewBuilder private func running(_ run: Run) -> some View {
        ProgressSegments(results: run.record.results, colourOf: colour(of:))
        if run.record.paused {
            HStack(spacing: 8) {
                Image(systemName: "pause.circle.fill").font(.title3).foregroundStyle(Theme.today)
                Text("Paused at step \(run.place) of \(run.total)").font(.subheadline.weight(.semibold))
                Spacer()
                Button("Carry on") { walk.carryOn() }.font(.subheadline.weight(.bold)).foregroundStyle(Theme.ink(Theme.today, scheme))
                    .accessibilityIdentifier("run-carry-on")
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .background(Theme.wash(Theme.today, scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        if let j = walk.justTicked, run.record.results.first(where: { $0.stepID == j.stepID })?.state.isTicked == true {
            // The tick says "ticked". Two quiet buttons of one size and one look (0.6.4); larger text puts them below the name.
            let below = AnyLayout(VStackLayout(alignment: .leading, spacing: 6)), beside = AnyLayout(HStackLayout(spacing: 6))
            let strip = textSize > .large ? below : beside, pair = textSize.isAccessibilitySize ? below : beside
            strip {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill").font(.title3).foregroundStyle(Theme.done)
                    Text(j.title).font(.subheadline.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.8)
                        .accessibilityLabel("\(j.title) ticked")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                pair {
                    stripButton("Note", "square.and.pencil") { noteText = ""; noteFor = j }.accessibilityIdentifier("run-note")
                    stripButton("Not done", "arrow.uturn.backward") { walk.notDone(j) }.accessibilityIdentifier("run-not-done")
                }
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
        addForToday(run)
        HStack(spacing: 16) {
            if !run.record.paused {
                Button { walk.pause() } label: { Label("Pause", systemImage: "pause.fill") }
                    .font(.footnote.weight(.semibold)).foregroundStyle(Theme.ink(Theme.today, scheme))
                    .accessibilityIdentifier("run-pause")
            }
            Button("Start over") { asksStartOver = true }.font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                .accessibilityIdentifier("run-start-over")
        }
        .padding(.top, 4)
    }

    /// A step for today only (0.2); 0.4: a page with "New step" at the top, then the library.
    private func addForToday(_ run: Run) -> some View {
        Button { addingStep = true } label: {
            Label("Add a step for today", systemImage: "plus.circle.fill").font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.onFill(part, scheme)).frame(maxWidth: .infinity).padding(.vertical, 8)
                .background(Theme.soft(part, scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }.accessibilityIdentifier("run-add-step")
    }

    private func stripButton(_ word: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: symbol).font(.body.weight(.semibold))
                Text(word).font(.subheadline.weight(.semibold)).lineLimit(1)
            }
            .foregroundStyle(Theme.ink(Theme.done, scheme))
            .frame(minWidth: stripWidth, minHeight: 28)
            .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .contentShape(Rectangle().inset(by: -6))
        }
        .buttonStyle(.plain)
    }

    private func step(_ r: StepResult) -> Step? { store.data.step(r.stepID) }
    private func colour(of r: StepResult) -> Color {
        if let s = step(r) { return s.shownColour }
        return Color(hex: AppCatalog.entry(r.app)?.hex ?? AppCatalog.plainHex)
    }
    private func symbol(of r: StepResult) -> String { step(r)?.shownSymbol ?? AppCatalog.entry(r.app)?.symbol ?? AppCatalog.plainSymbol }

    /// The step card (0.4): washed in the part's colour (yellow morning, lilac evening) with a strong border,
    /// the app's real icon, the Open button in the app's colour, and Back, Skip, Done low in thumb reach.
    private func bigCard(_ r: StepResult, _ run: Run) -> some View {
        let s = step(r), c = colour(of: r)
        let hasLink = !(s?.link.isEmpty ?? true)
        let ink = Theme.onFill(part, scheme)
        return VStack(spacing: 8) {
            Text("About \(walk.minutesLeft) min left").font(.footnote.weight(.semibold))
                .accessibilityIdentifier("run-place")
            AppIconView(app: s.map { $0.symbol.isEmpty ? $0.app : "" } ?? r.app, symbol: symbol(of: r), colour: c, size: 76)
            Text(r.title).font(.largeTitle.weight(.heavy)).multilineTextAlignment(.center).minimumScaleFactor(0.6).lineLimit(2)
                .accessibilityIdentifier("run-title")
            if let line = s?.line, !line.isEmpty { Text(line).font(.title3).multilineTextAlignment(.center) }
            Spacer(minLength: 10)
            Button { walk.open(r) } label: {
                Text(s?.openWords ?? "Done").font(.title3.weight(.bold)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 13)
                    .background(c, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .keyboardShortcut(hasLink ? .return : .space, modifiers: [])
            .accessibilityIdentifier("run-open")
            // Low on the card, in thumb reach (0.2). Keys on an iPad keyboard: B = Back, S = Skip, Space = Done.
            HStack(spacing: 8) {
                if run.place > 1 {
                    Button { walk.back() } label: { thumbButton("Back", "chevron.left", ink: ink, filled: false) }
                        .keyboardShortcut("b", modifiers: []).accessibilityIdentifier("run-back")
                }
                Button { askSkip = r } label: { thumbButton("Skip", "arrow.right.circle", ink: ink, filled: false) }
                    .keyboardShortcut("s", modifiers: []).accessibilityIdentifier("run-skip")
                if hasLink {
                    Button { walk.done(r) } label: { thumbButton("Done", "checkmark", ink: ink, filled: true) }
                        .keyboardShortcut(.space, modifiers: []).accessibilityIdentifier("run-done")
                }
            }
            .padding(.top, 2)
        }
        .foregroundStyle(ink)
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 360)
        .background(Theme.fill(part, scheme), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(Theme.strong(part), lineWidth: 2.5))
    }

    private func thumbButton(_ word: String, _ symbol: String, ink: Color, filled: Bool) -> some View {
        Label(word, systemImage: symbol).font(.headline).foregroundStyle(filled ? Theme.fill(part, scheme) : ink)
            .frame(maxWidth: .infinity).padding(.vertical, 12)
            .background(filled ? ink : Theme.card(scheme).opacity(0.85), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func nextCard(_ r: StepResult) -> some View {
        let s = step(r)
        return StepRow(step: s, title: "Next \u{00B7} " + r.title, line: "", reading: tiles.reading(s?.tile ?? ""), state: .open,
                       symbol: symbol(of: r), colour: colour(of: r))
    }

    /// Every step with its state — beside the big card on the iPad, and on the finished page.
    @ViewBuilder private func allSteps(_ run: Run, canTakeBack: Bool = false) -> some View {
        ForEach(run.record.results) { r in
            let s = step(r)
            StepRow(step: s, title: r.title, line: s?.line ?? "", reading: tiles.reading(s?.tile ?? ""), state: r.state,
                    isCurrent: run.current?.stepID == r.stepID, symbol: symbol(of: r), colour: colour(of: r),
                    takeBack: canTakeBack && r.state != .open ? { walk.notDone(r) } : nil, note: r.note, reason: r.reason)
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
            Text(rec.listName + (rec.endedAt.map { " \u{00B7} \(max(1, Int($0.timeIntervalSince(rec.startedAt) / 60))) min" } ?? "")).font(.subheadline).opacity(0.9)
        }
        .foregroundStyle(.white).padding(16).frame(maxWidth: .infinity)
        .background(Theme.done, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        Button { openDiary() } label: { Label("Write in your diary", systemImage: "pencil.line") }
            .buttonStyle(MainButtonStyle(colour: Color(hex: AppCatalog.entry("paragon")?.hex ?? "E8604C")))
            .accessibilityIdentifier("finished-diary")
        allSteps(run, canTakeBack: true)
        upNext
        Button("Start over") { asksStartOver = true }.font(.footnote.weight(.semibold)).foregroundStyle(.secondary).padding(.top, 4)
    }

    /// The diary lives in PARAGON: its capture page (0.2).
    private func openDiary() {
        guard let url = URL(string: "amspara://capture") else { return }
        UIApplication.shared.open(url, options: [:]) { ok in
            if !ok { Task { @MainActor in walk.problem = "PARAGON did not open. It may not be on this \(Device.name)." } }
        }
    }

    @ViewBuilder private var upNext: some View {
        let n = WeekClock.next(day: now.day, slot: now.slot)
        if let list = WeekClock.plannedList(day: n.day, part: n.slot.part, data: store.data) {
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
    var note: String = ""
    var reason: String = ""
    @Environment(\.colorScheme) private var scheme

    /// The small line under the title; "" = none.
    private var under: String {
        state == .selfDone ? "ticked by itself" : state == .skipped ? "skipped" + (reason.isEmpty ? "" : " \u{00B7} " + reason) : (note.isEmpty ? line : "\u{201C}" + note + "\u{201D}")
    }
    private var c: Color { colour ?? step?.shownColour ?? Color(hex: AppCatalog.plainHex) }
    var body: some View {
        HStack(spacing: 8) {
            ZStack(alignment: .bottomTrailing) {
                if state == .skipped {
                    IconBadge(symbol: symbol ?? step?.shownSymbol ?? AppCatalog.plainSymbol, colour: Theme.skipped)
                } else {
                    AppIconView(app: step.map { $0.symbol.isEmpty ? $0.app : "" } ?? "", symbol: symbol ?? step?.shownSymbol ?? AppCatalog.plainSymbol, colour: c)
                }
                if state.isTicked {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 17)).foregroundStyle(.white, Theme.done).offset(x: 5, y: 5)
                } else if state == .skipped {
                    Image(systemName: "arrow.right.circle.fill").font(.system(size: 17)).foregroundStyle(.white, Theme.skipped).offset(x: 5, y: 5)
                }
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.subheadline.weight(.bold)).lineLimit(1)
                if !under.isEmpty { Text(under).font(.footnote).foregroundStyle(.secondary).lineLimit(1) }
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

/// "Why skip?" (0.4): asked as a clear question BEFORE the step is skipped. One answer, then skip this step
/// or the whole walk-through (every step left).
struct SkipQuestion: View {
    let result: StepResult
    let left: Int
    let part: PartOfDay
    var answer: (_ reason: String, _ all: Bool) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var reason = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                Text("Why skip \u{201C}\(result.title)\u{201D}?").font(.title3.weight(.bold)).multilineTextAlignment(.center)
                    .accessibilityIdentifier("skip-question")
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                    ForEach(StepResult.reasons, id: \.self) { why in
                        Button { reason = reason == why ? "" : why } label: {
                            Text(why.prefix(1).uppercased() + why.dropFirst()).font(.subheadline.weight(.semibold))
                                .foregroundStyle(reason == why ? Theme.fill(part, scheme) : Theme.onFill(part, scheme))
                                .frame(maxWidth: .infinity).padding(.vertical, 10)
                                .background(reason == why ? Theme.onFill(part, scheme) : Theme.soft(part, scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .accessibilityIdentifier("run-reason-\(why.replacingOccurrences(of: " ", with: "-"))")
                    }
                }
                Button { answer(reason, false); dismiss() } label: { Label("Skip this step", systemImage: "arrow.right.circle.fill") }
                    .buttonStyle(MainButtonStyle(colour: Theme.strong(part).mix(with: .black, by: 0.15)))
                    .accessibilityIdentifier("skip-step")
                if left > 1 {
                    Button { answer(reason, true) ; dismiss() } label: {
                        Label("Skip the whole walk-through (\(left) steps)", systemImage: "forward.end.fill").font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity).padding(.vertical, 9)
                    }
                    .buttonStyle(.bordered).tint(Theme.warn)
                    .accessibilityIdentifier("skip-all")
                }
                Spacer(minLength: 0)
            }
            .padding(Theme.edge)
            .background(Theme.page(scheme).ignoresSafeArea())
            .navigationTitle("Skip").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("skip-cancel") } }
        }
    }
}

/// "Add a step for today" (0.4): New step at the top (a new step is also kept in the library), then the library.
struct AddForTodaySheet: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var walk: Walk
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var making: Step?

    var body: some View {
        let inRun = Set(walk.run?.record.results.map(\.stepID) ?? [])
        let free = store.data.liveSteps.filter { !inRun.contains($0.id) }.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.gap) {
                    Button { making = Step(title: "", line: "") } label: { Label("New step", systemImage: "plus") }
                        .buttonStyle(MainButtonStyle(colour: Theme.plan)).accessibilityIdentifier("today-new-step")
                    if !free.isEmpty { PartHeading(text: "From your steps", colour: Theme.plan) }
                    ForEach(free) { s in
                        Button { walk.addForToday(s); dismiss() } label: {
                            HStack(spacing: 8) {
                                s.icon()
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(s.title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
                                    if !s.line.isEmpty { Text(s.line).font(.footnote).foregroundStyle(.secondary).lineLimit(1) }
                                }
                                Spacer(minLength: 4)
                                Image(systemName: "plus.circle.fill").font(.title3).foregroundStyle(Theme.ink(Theme.plan, scheme))
                            }
                            .padding(6)
                            .background(Theme.card(scheme), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("today-add-\(s.id)")
                    }
                }
                .padding(Theme.edge)
            }
            .background(Theme.page(scheme).ignoresSafeArea())
            .navigationTitle("Add a step for today").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("add-today-cancel") } }
            .sheet(item: $making) { s in
                StepEditor(step: s, onSaved: { saved in walk.addForToday(saved); dismiss() })
            }
        }
    }
}
