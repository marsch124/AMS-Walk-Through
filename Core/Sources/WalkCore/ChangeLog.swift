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
            "Coming back to this app ticks the step by itself, but only when you really left the app, for at least 3 seconds and at most 3 hours, during the same walk-through.",
            "On the step card, \"Skip\" is at the left and \"Done\" at the right. \"Not done\" for the step just ticked sits in a green strip above the card, and it keeps the step open: the step does not tick itself again.",
            "A step that stands twice in a list is walked once. The list editor never adds a step twice.",
            "A walk-through under way stays on screen for one more hour after its time ends: until 15:00 for a morning one, until 03:00 for an evening one.",
            "A step is an app, the page to open, one line saying what to do there, must or optional, and about how many minutes.",
            "All steps live in one shared library.",
            "A list is a named walk-through, such as \"Workday evening\", made of steps in order.",
            "The week grid has 14 places: a morning and an evening for each of the 7 days. Each place gets a list, or none, and a reminder time: 03:00 to 14:59 for a morning place, 15:00 to 23:59 for an evening place.",
            "Tiles are small cards with a figure and a tiny picture: Wealth, Budget, Calendar, Tasks, Habits, Sleep, Training, Weather, PackTrack, CountDown, Subscriptions, Health Mgt, Reading, Ferment Log and Seedboard.",
            "A step card shows the tile of its app. When the tile says nothing is open there, the step ticks itself and says \"ticked by itself\".",
            "Sleep shows the night that ended on the morning of the walk-through's day. Evening tiles look at the day after the walk-through's day, also after midnight.",
            "The Board shows all the tiles you chose, three across. Drag to arrange them. Tap a tile to open its app.",
            "In this version only Calendar, Weather and Sleep show figures; they come from the iPhone or iPad itself. The other tiles show the name and \"Open\".",
            "PackTrack and CountDown are web apps: they can be opened, but their figures cannot be read.",
            "\"Short version\" runs only the must steps.",
            "Reminders: one notification for each place, at its time. They are planned again after every change.",
            "In Plan, \"New list\" is only a draft until you press Save. On iPad, switching away from unsaved changes asks Save, Discard changes or Keep editing. On iPhone the list editor is a full page with Cancel and Save. A list removed on another device never comes back.",
            "A step used in several lists asks \"Change it everywhere\" or \"Save as a new step\". A step removed on another device says so.",
            "Today: while the app is still looking for your data in iCloud there is a button \"Start without waiting\". When the shared file is damaged there is \"Carry on with this device\". A failed save shows a strip \"Not saved\". \"Start with examples\" works once the data file is ready.",
            "History shows a month with one small mark for each morning and evening: full, part, skipped or blank. A day shows a dotted ring for a step never reached. It also shows the steps skipped most. There is no counter that falls to zero.",
            "Four tabs: Today, Board, Plan and History. The gear opens Settings.",
            "On iPad, Plan shows the week grid, the list and the step library side by side.",
            "Your data syncs through iCloud.",
            "Signs: skipped is a grey arrow in a circle everywhere, also on the Skip button. Sleep has a bed as its symbol. In the Board's tile chooser \"Shown\" has an eye and \"Show\" a crossed-out eye. In Settings an allowed permission shows an open lock. The cards in History all use the History colour.",
            "Settings has \"How it works\" with a list of the signs, and this page, \"What's new\".",
            "How it works has a picture of the real screen for 7 parts, day and night, with numbered circles that match the numbered lines.",
        ], changed: [], fixed: []),
    ]
    public static var newest: ChangeEntry { entries[0] }
}
