import Foundation

// "How it works" as data, so a test can check it (one short sentence per line, 2–5 lines a part).
// The screens only draw it. The truth is the code: a line describes only what is on a screen in this version.

public enum Guide {
    public static let appVersion = "0.6.5"

    /// A numbered circle on a picture, given as fractions (0…1) of the picture's width and height.
    public struct Circle: Sendable, Equatable {
        public let number: Int
        public let x: Double
        public let y: Double
        public init(_ number: Int, x: Double, y: Double) { self.number = number; self.x = x; self.y = y }
    }

    /// One line: one short sentence. A number 1…9 matches a numbered circle on the picture.
    public struct Line: Sendable, Equatable {
        public let number: Int?
        public let text: String
        public init(_ text: String, number: Int? = nil) { self.number = number; self.text = text }
    }

    /// One mark or colour with its meaning in a few plain words.
    public struct Sign: Sendable, Equatable, Identifiable {
        public let id: String
        public let symbol: String
        public let hex: String
        public let name: String
        public let meaning: String
        public init(id: String, symbol: String, hex: String, name: String, meaning: String) {
            self.id = id; self.symbol = symbol; self.hex = hex; self.name = name; self.meaning = meaning
        }
    }

    public struct Part: Sendable, Equatable, Identifiable {
        public let id: String
        public let title: String
        /// An SF Symbol.
        public let symbol: String
        public let hex: String
        /// Asset name without the `-day` / `-night` ending; nil = no picture.
        public let picture: String?
        public let lines: [Line]
        public let circles: [Circle]
        public let signs: [Sign]
    }

    private static func part(_ id: String, _ title: String, _ symbol: String, _ hex: String, picture: String? = nil,
                             circles: [Circle] = [], signs: [Sign] = [], _ lines: [Line]) -> Part {
        Part(id: id, title: title, symbol: symbol, hex: hex, picture: picture, lines: lines, circles: circles, signs: signs)
    }

    public static let signs: [Sign] = [
        Sign(id: "done", symbol: "checkmark.circle.fill", hex: "2E9E5B", name: "Green tick in a circle", meaning: "This step is done."),
        Sign(id: "byitself", symbol: "checkmark.circle.fill", hex: "2E9E5B", name: "\"Ticked by itself\"", meaning: "Under a tick: nothing was open in that app."),
        Sign(id: "skipped", symbol: "arrow.right.circle.fill", hex: "8A8794", name: "Grey arrow in a circle", meaning: "This step was skipped."),
        Sign(id: "notreached", symbol: "circle.dotted", hex: "8A8794", name: "Dotted ring", meaning: "A step the walk-through never reached."),
        Sign(id: "bars", symbol: "minus", hex: "2E9E5B", name: "Row of short bars", meaning: "One bar a step: green ticked, grey skipped, coloured now."),
        Sign(id: "colour", symbol: "paintpalette.fill", hex: "D9821F", name: "One colour for each app", meaning: "An app has the same colour on every screen."),
        Sign(id: "must", symbol: "star.fill", hex: "4F5BD5", name: "Star", meaning: "A must step. The Short version keeps it."),
        Sign(id: "morning", symbol: "sunrise.fill", hex: "E0A800", name: "Sunrise, yellow", meaning: "Morning: its card, chip and list."),
        Sign(id: "evening", symbol: "moon.stars.fill", hex: "8E6FE0", name: "Moon with stars, lilac", meaning: "Evening: its card, chip and list."),
        Sign(id: "quiet", symbol: "bell.slash.fill", hex: "8A8794", name: "Crossed-out bell", meaning: "Plan: this place has no reminder."),
        Sign(id: "shown", symbol: "eye.fill", hex: "D9821F", name: "Eye", meaning: "Tile chooser: this tile is on the Board."),
        Sign(id: "hidden", symbol: "eye.slash", hex: "8A8794", name: "Crossed-out eye", meaning: "Tile chooser: this tile is not on the Board."),
        Sign(id: "allowed", symbol: "lock.open.fill", hex: "2E9E5B", name: "Open lock", meaning: "Settings: the app may read this."),
        Sign(id: "full", symbol: "circle.fill", hex: "2E9E5B", name: "Full circle", meaning: "Month view: every step was ticked."),
        Sign(id: "some", symbol: "circle.lefthalf.filled", hex: "E07A2E", name: "Half circle", meaning: "Month view: some steps were ticked."),
        Sign(id: "none", symbol: "circle", hex: "8A8794", name: "Grey ring", meaning: "Month view: planned, but nothing was ticked."),
        Sign(id: "blank", symbol: "square.dashed", hex: "B5B2BE", name: "No mark at all", meaning: "Month view: nothing was planned, or you were away."),
        Sign(id: "paused", symbol: "pause.circle.fill", hex: "6A4FC4", name: "Pause in a circle", meaning: "Today: this walk-through is paused."),
        Sign(id: "demo", symbol: "rectangle.dashed", hex: "C2378A", name: "\"Demo\" on a tile", meaning: "Invented example figures, not yours."),
        Sign(id: "hint", symbol: "lightbulb.fill", hex: "B8336A", name: "Light bulb", meaning: "History: a hint for a step skipped often."),
        Sign(id: "away", symbol: "airplane", hex: "4F5BD5", name: "Aeroplane", meaning: "Days away: no walk-throughs, no reminders."),
        Sign(id: "holiday", symbol: "flag.fill", hex: "B8336A", name: "Flag", meaning: "A public holiday: Sunday's list runs."),
        Sign(id: "repeat", symbol: "repeat", hex: "B8336A", name: "\"every other week\", \"1st in month\"", meaning: "Under a step: it does not come every time."),
        Sign(id: "todayonly", symbol: "plus.circle.fill", hex: "6A4FC4", name: "\"today only\"", meaning: "A step added for one day, not in the list."),
        Sign(id: "dayletter", symbol: "circle.fill", hex: "4F5BD5", name: "Filled day letter", meaning: "Plan: this list runs on that day. Tap to put it there or take it off."),
        Sign(id: "complaints", symbol: "circle.circle.fill", hex: "AF52DE", name: "Purple ring in a ring", meaning: "Stop Complaining: days without complaining, out of 21."),
        Sign(id: "addchip", symbol: "plus", hex: "4F5BD5", name: "Dashed \"+ Add\"", meaning: "Plan: nothing is planned here yet. Tap it to pick a list."),
        Sign(id: "appicon", symbol: "app.fill", hex: "8A8794", name: "A real app icon", meaning: "That is the app itself, on a tile or a step."),
        Sign(id: "course", symbol: "graduationcap.fill", hex: "D9821F", name: "Cap", meaning: "Opens a course: a practice page in the browser."),
        Sign(id: "needsyou", symbol: "capsule.fill", hex: "3A3A3A", name: "Dark \"Needs you\" with a white edge", meaning: "On a tile: something waits for you in that app now. (\"Demo\" is white.)"),
        Sign(id: "trend", symbol: "arrow.up", hex: "D9821F", name: "Small arrow up, down or =", meaning: "On a tile: the change since yesterday."),
        Sign(id: "ring", symbol: "progress.indicator", hex: "8E6FE0", name: "Solid ring around a sun or moon", meaning: "Board: how much of this walk-through is done."),
        Sign(id: "allowtile", symbol: "lock.fill", hex: "8A8794", name: "\"Allow in Settings\" on a tile", meaning: "That tile needs your yes first; a tap takes you there."),
        Sign(id: "now", symbol: "clock.fill", hex: "D9821F", name: "\"Now\" card", meaning: "What comes next today, counted down by the minute."),
        Sign(id: "week7", symbol: "chart.xyaxis.line", hex: "D9821F", name: "Line with \"7 days\"", meaning: "On a tile: the last (or next) seven days."),
    ]

    public static let parts: [Part] = [
        part("run", "A walk-through", "figure.walk", "6A4FC4", picture: "guide-run", circles: [Circle(1, x: 0.9, y: 0.528), Circle(2, x: 0.5, y: 0.593)], [
            Line("Each step opens another app on the right page; in the morning Tracking opens on Yesterday.", number: 1),
            Line("After a tick, \"Add a note\" keeps a few words, and \"Not done\" takes the tick back."),
            Line("\"Back\", \"Skip\" and \"Done\" sit low on the card; on an iPad keyboard press B, S or Space.", number: 2),
            Line("\"Skip\" asks why; \"Skip the whole walk-through\" ends it. Coming back from an app ticks the step."),
            Line("\"Pause\" keeps it for 12 hours; \"Add a step for today\" adds one, even a new one, just this once."),
        ]),
        part("today", "Today", "sun.max.fill", "6A4FC4", picture: "guide-today", circles: [Circle(1, x: 0.64, y: 0.098), Circle(2, x: 0.92, y: 0.297), Circle(3, x: 0.92, y: 0.356)], [
            Line("Today shows the morning (yellow) and the evening (lilac) of this day.", number: 1),
            Line("The big button starts the next walk-through.", number: 2),
            Line("\"Short version\" runs only the must steps.", number: 3),
            Line("On a step, the card says about how many minutes are left."),
            Line("On a public holiday Sunday's list runs; on days away none does."),
        ]),
        part("board", "The Board", "square.grid.3x3.fill", "D9821F", picture: "guide-board", circles: [Circle(1, x: 0.25, y: 0.147), Circle(2, x: 0.72, y: 0.1), Circle(3, x: 0.87, y: 0.31)], [
            Line("Morning (yellow) and evening (lilac) each have their own Board.", number: 1),
            Line("\"Now\" says what comes next today; the ring card shows your walk-through and \"Go on\".", number: 3),
            Line("\"Tiles\" chooses the tiles; \"Needs you\" tiles come first, arrows show the change since yesterday.", number: 2),
            Line("Tap a tile for its card with 7 days and details; a tile that says \"Open\" opens its app."),
            Line("Touch and hold: \"Course\" and \"Open\"; hold and move to drag it."),
        ]),
        part("week", "Plan", "calendar", "4F5BD5", picture: "guide-week", circles: [Circle(1, x: 0.2, y: 0.146), Circle(2, x: 0.6, y: 0.451), Circle(3, x: 0.62, y: 0.83)], [
            Line("\"Week\" shows 7 days, each with a yellow morning chip and a lilac evening chip.", number: 1),
            Line("A dashed \"+ Add\" is an empty place; tap a chip to pick its list and time.", number: 2),
            Line("Each list card has the letters M T W T F S S; tap one to put the list on that day or take it off.", number: 3),
            Line("Touch a day's name to copy it; below are days away and holidays that walk Sunday's lists."),
            Line("On iPad the plan, the list and the steps stand side by side."),
        ]),
        part("list", "A list", "list.bullet.rectangle.fill", "2F6FB7", picture: "guide-list", circles: [Circle(1, x: 0.7, y: 0.175), Circle(2, x: 0.68, y: 0.298), Circle(3, x: 0.74, y: 0.095)], [
            Line("A list is a named walk-through, such as \"Workday evening\".", number: 1),
            Line("It is made of steps, in the order you set.", number: 2),
            Line("\"Try it\" shows its cards one by one; nothing is saved, no app opens."),
            Line("\"Ready-made\" makes a Workday, Weekend or Travel day list in one tap."),
            Line("A new list is only a draft until you press Save.", number: 3),
        ]),
        part("step", "A step", "arrow.up.forward.app.fill", "E8604C", picture: "guide-step", circles: [Circle(1, x: 0.2, y: 0.18), Circle(2, x: 0.4, y: 0.935)], [
            Line("A step is an app, the page to open and one line to do there.", number: 1),
            Line("It is a must step or an optional one, with about how many minutes it takes."),
            Line("How often: every time, every other week, or the first of its weekday in a month."),
            Line("Its card shows the tile of its app; a step can open Fantastical or Garmin Connect.", number: 2),
            Line("When the tile says nothing is open, the step ticks itself."),
        ]),
        part("garmin", "Garmin sleep tip", "bed.double.fill", "1E3A5F", [
            Line("Last night's sleep reaches Apple Health only after Garmin Connect was opened."),
            Line("Walk Through cannot make Garmin sync by itself."),
            Line("So the ready-made morning lists start with \"Garmin Connect: sync last night's sleep\"."),
            Line("Do that step first, and the Sleep tile has last night."),
        ]),
        part("reminders", "Reminders", "bell.fill", "C0392B", [
            Line("Each place sends one reminder at its time: a rising chime in the morning, a falling one at night."),
            Line("Tap the reminder: step 1 starts at once."),
            Line("Touch and hold it for \"Later\": 10, 30 or 60 minutes."),
            Line("A second nudge comes 20 minutes later if you have not started."),
            Line("No reminder once started, on days away, or for a place with no list."),
        ]),
        part("history", "History", "chart.bar.xaxis", "B8336A", picture: "guide-history", circles: [Circle(1, x: 0.74, y: 0.166), Circle(2, x: 0.82, y: 0.462), Circle(3, x: 0.6, y: 0.722)], [
            Line("History shows a month, or a year, one mark for each morning and evening.", number: 1),
            Line("A mark says full, part, skipped or blank. Tap a day for its steps, reasons and notes.", number: 2),
            Line("Below: minutes per walk-through, week by week."),
            Line("Then the steps skipped most, with a hint to make one optional.", number: 3),
            Line("\"Save History as a file\" makes a spreadsheet file."),
        ]),
        part("figures", "Where the figures come from", "gauge.with.dots.needle.67percent", "2F8F6B", [
            Line("Calendar, Weather and Sleep come from this iPhone or iPad itself."),
            Line("Tracking sends its count (\"4 of 6\"), Stop Complaining its days (\"7 of 21\"); other apps follow later."),
            Line("\"Example figures\" in Settings fills empty tiles with invented ones, marked Demo."),
            Line("\"Test all links\" in Settings shows which apps open from here; once a day a red note on Today names one that stopped."),
            Line("Try It, Places We Like, Paper In and Home Watch open through TestFlight: press Done yourself."),
        ]),
        part("signs", "Signs in this app", "signpost.right.fill", "7A5AA6", signs: signs, [
            Line("Every mark and colour that means something is listed here."),
            Line("A mark means one thing in the whole app."),
        ]),
        part("words", "Words in this app", "text.book.closed.fill", "4F5BD5", [
            Line("Step: an app, a page to open and one line to do there."),
            Line("List: a named walk-through made of steps in order."),
            Line("Place: one morning or one evening of the week; it has a list and a reminder time."),
            Line("Tile: a small card with a figure and a tiny picture."),
            Line("Must step: a step the Short version keeps. Short version: a run of only the must steps."),
        ]),
    ]
}
