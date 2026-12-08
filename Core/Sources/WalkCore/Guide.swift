import Foundation

// "How it works" as data, so a test can check it (one short sentence per line, 2–5 lines a part).
// The screens only draw it. The truth is the code: a line describes only what is on a screen in this version.

public enum Guide {
    public static let appVersion = "0.1"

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
        Sign(id: "morning", symbol: "sunrise.fill", hex: "4F5BD5", name: "Sunrise", meaning: "The morning place of a day."),
        Sign(id: "evening", symbol: "moon.stars.fill", hex: "4F5BD5", name: "Moon with stars", meaning: "The evening place of a day."),
        Sign(id: "empty", symbol: "plus", hex: "4F5BD5", name: "Plus in a dashed box", meaning: "Week: nothing is planned here. Tap it to pick a list."),
        Sign(id: "quiet", symbol: "bell.slash.fill", hex: "8A8794", name: "Crossed-out bell", meaning: "Week: this place has no reminder."),
        Sign(id: "shown", symbol: "eye.fill", hex: "D9821F", name: "Eye", meaning: "Tile chooser: this tile is on the Board."),
        Sign(id: "hidden", symbol: "eye.slash", hex: "8A8794", name: "Crossed-out eye", meaning: "Tile chooser: this tile is not on the Board."),
        Sign(id: "allowed", symbol: "lock.open.fill", hex: "2E9E5B", name: "Open lock", meaning: "Settings: the app may read this."),
        Sign(id: "full", symbol: "circle.fill", hex: "2E9E5B", name: "Full circle", meaning: "Month view: every step was ticked."),
        Sign(id: "some", symbol: "circle.lefthalf.filled", hex: "E0A21A", name: "Half circle", meaning: "Month view: some steps were ticked."),
        Sign(id: "none", symbol: "circle", hex: "8A8794", name: "Grey ring", meaning: "Month view: planned, but nothing was ticked."),
        Sign(id: "blank", symbol: "square.dashed", hex: "B5B2BE", name: "No mark at all", meaning: "Month view: nothing was planned."),
    ]

    public static let parts: [Part] = [
        part("run", "A walk-through", "figure.walk", "6A4FC4", picture: "guide-run", circles: [Circle(1, x: 0.93, y: 0.567), Circle(2, x: 0.5, y: 0.617)], [
            Line("One press on Start begins the walk-through."),
            Line("Each step opens another app on the right page.", number: 1),
            Line("Coming back ticks the step if you really left this app for 3 seconds or more."),
            Line("\"Not done\" takes the tick back and keeps the step open."),
            Line("\"Skip\" (left) passes the step; \"Done\" (right) ticks it without opening the app.", number: 2),
        ]),
        part("today", "Today", "sun.max.fill", "6A4FC4", picture: "guide-today", circles: [Circle(1, x: 0.64, y: 0.098), Circle(2, x: 0.92, y: 0.263), Circle(3, x: 0.92, y: 0.322)], [
            Line("Today shows the morning and the evening of this day.", number: 1),
            Line("A walk-through under way stays on screen for one more hour after its time ends."),
            Line("The big button starts the next walk-through.", number: 2),
            Line("\"Short version\" runs only the must steps.", number: 3),
            Line("A strip \"Not saved\" says when a save failed."),
        ]),
        part("board", "The Board", "square.grid.3x3.fill", "D9821F", picture: "guide-board", circles: [Circle(1, x: 0.25, y: 0.355), Circle(2, x: 0.63, y: 0.1)], [
            Line("The Board shows the tiles you chose, three across.", number: 1),
            Line("Drag a tile to move it."),
            Line("Tap a tile to open its app."),
            Line("A tile that has no figure shows the name and \"Open\"."),
            Line("\"Tiles\" chooses which tiles show: an eye means shown, a crossed-out eye means hidden.", number: 2),
        ]),
        part("week", "The week grid", "calendar", "4F5BD5", picture: "guide-week", circles: [Circle(1, x: 0.2, y: 0.146), Circle(2, x: 0.6, y: 0.451), Circle(3, x: 0.545, y: 0.2)], [
            Line("The grid has 14 places: a morning and an evening for each day.", number: 1),
            Line("Each place gets one list, or none.", number: 2),
            Line("Each place has its own reminder time: 03:00 to 14:59 in the morning, 15:00 to 23:59 in the evening.", number: 3),
            Line("On iPad the grid, the list and the steps stand side by side."),
        ]),
        part("list", "A list", "list.bullet.rectangle.fill", "2F6FB7", picture: "guide-list", circles: [Circle(1, x: 0.7, y: 0.175), Circle(2, x: 0.68, y: 0.298), Circle(3, x: 0.74, y: 0.095)], [
            Line("A list is a named walk-through, such as \"Workday evening\".", number: 1),
            Line("It is made of steps, in the order you set.", number: 2),
            Line("Drag a step to move it. A step stands only once in a list."),
            Line("One list can serve many places."),
            Line("A new list is only a draft until you press Save.", number: 3),
        ]),
        part("step", "A step", "arrow.up.forward.app.fill", "E8604C", picture: "guide-step", circles: [Circle(1, x: 0.2, y: 0.18), Circle(2, x: 0.4, y: 0.935)], [
            Line("A step is an app, the page to open and one line to do there.", number: 1),
            Line("It is a must step or an optional one, with about how many minutes it takes."),
            Line("A step used in several lists asks: change it everywhere, or save as a new step."),
            Line("Its card shows the tile of its app.", number: 2),
            Line("When the tile says nothing is open, the step ticks itself."),
        ]),
        part("reminders", "Reminders", "bell.fill", "C0392B", [
            Line("Each place sends one notification at its time."),
            Line("A place with no list sends none."),
            Line("The reminder time is set on the week grid."),
            Line("Reminders are planned again after every change."),
        ]),
        part("history", "History", "chart.bar.xaxis", "B8336A", picture: "guide-history", circles: [Circle(1, x: 0.74, y: 0.166), Circle(2, x: 0.82, y: 0.462), Circle(3, x: 0.62, y: 0.523)], [
            Line("History shows a month, one small mark for each morning and evening.", number: 1),
            Line("A mark says full, part, skipped or blank.", number: 2),
            Line("In a day, a dotted ring is a step you never reached."),
            Line("Below the month you see the steps skipped most.", number: 3),
            Line("There is no counter that falls to zero."),
        ]),
        part("figures", "Where the figures come from", "gauge.with.dots.needle.67percent", "2F8F6B", [
            Line("In version 0.1 only Calendar, Weather and Sleep show figures."),
            Line("Those figures come from this iPhone or iPad itself."),
            Line("Sleep shows the night that ended on the morning of the walk-through's day."),
            Line("The tiles of other apps show the name and \"Open\"."),
            Line("PackTrack and CountDown are web apps: they open, but their figures cannot be read."),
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
