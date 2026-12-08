import Foundation

// "What's new": every version, newest first. All words are plain English.

public struct ChangeEntry: Sendable, Equatable, Identifiable {
    public let version: String
    public let date: String
    public let new: [String]
    public let changed: [String]
    public let fixed: [String]
    public var id: String { version }
}

public enum ChangeLog {
    public static let entries: [ChangeEntry] = [
        ChangeEntry(version: "0.1", date: "8 Dec 2026", new: [
            "AMS Walk Through takes you through your other apps, one by one, every morning and every evening.",
            "One press on Start begins a walk-through. Each step opens another app on the right page.",
            "Coming back to this app ticks the step by itself. \"Not done\" takes the tick back. \"Skip\" skips the step.",
            "A step is an app, the page to open, one line saying what to do there, must or optional, and about how many minutes.",
            "All steps live in one shared library.",
            "A list is a named walk-through, such as \"Workday evening\", made of steps in order.",
            "The week grid has 14 places: a morning and an evening for each of the 7 days. Each place gets a list, or none, and a reminder time.",
            "Tiles are small cards with a figure and a tiny picture: Wealth, Budget, Calendar, Tasks, Habits, Sleep, Training, Weather, PackTrack, CountDown, Subscriptions, Health Mgt, Reading, Ferment Log and Seedboard.",
            "A step card shows the tile of its app. When the tile says nothing is open there, the step ticks itself and says \"ticked by itself\".",
            "The Board shows all the tiles you chose, three across. Drag to arrange them. Tap a tile to open its app.",
            "In this version only Calendar, Weather and Sleep show figures; they come from the iPhone itself. The other tiles show the name and \"Open\".",
            "PackTrack and CountDown are web apps: they can be opened, but their figures cannot be read.",
            "\"Short version\" runs only the must steps.",
            "Reminders: one notification for each place, at its time.",
            "History shows a month with one small mark for each morning and evening: full, part, skipped or blank. It also shows the steps skipped most. There is no counter that falls to zero.",
            "Four tabs: Today, Board, Plan and History. The gear opens Settings.",
            "On iPad, Plan shows the week grid, the list and the step library side by side.",
            "Your data syncs through iCloud.",
            "Settings has \"How it works\" with pictures and a list of the signs, and this page, \"What's new\".",
        ], changed: [], fixed: []),
    ]
    public static var newest: ChangeEntry { entries[0] }
}
