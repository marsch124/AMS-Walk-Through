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
        ChangeEntry(version: "0.6.8", date: "1 Jan 2027", new: [], changed: [
            "A search in every long list. A step's app grid and its tile grid have a search field above them: type a few letters and only those stay. \u{201C}Another app\u{201D} is always there. The grids themselves are unchanged.",
            "The Board's \u{201C}Tiles\u{201D} sheet has the same search field. While you search, rows cannot be dragged; empty the field to drag again.",
            "\u{201C}Walk another list now\u{201D} opens a list with a search field. Before: a plain menu. In Plan, \u{201C}Which list\u{201D} gets a search field once there are more than ten lists.",
        ], fixed: []),
        ChangeEntry(version: "0.6.7", date: "31 Dec 2026", new: [], changed: [
            "Every box you type in now has a clear frame, by day and by night: a step's title and \u{201C}What to do there\u{201D}, the name and link of another app, and a list's name. Before: only faint words, or plain text with no frame.",
        ], fixed: []),
        ChangeEntry(version: "0.6.6", date: "31 Dec 2026", new: [
            "Four more of your apps can be a step: Garage, Golf Companion, Just in Case and Reuse Companion. Pick one in a step's app grid.",
        ], changed: [
            "Apps a step can open: 39 now, 35 before.",
            "Try It, Places We Like, Paper In and Home Watch open directly once their newest version is on the device. Before, they opened their page in TestFlight.",
            "An app whose newest version is not on the device yet still opens its page in TestFlight; press Done yourself then.",
        ], fixed: []),
        ChangeEntry(version: "0.6.5", date: "31 Dec 2026", new: [
            "Six of your new apps can be a step: Try It, Form Check, Places We Like, Paper In, Podcast Notes and Home Watch. Pick one in a step's app grid. Usage Meter is not there: it runs only on the Mac.",
            "Form Check and Podcast Notes open directly. Try It, Places We Like, Paper In and Home Watch have no address of their own yet: their step opens the app's page in TestFlight, where you tap Open. Such a step does not tick itself when you come back; press Done.",
        ], changed: [
            "Apps a step can open: 35 now, 29 before.",
            "\"Test all links\" in Settings says \"TestFlight\" for a new app that does not answer directly yet.",
        ], fixed: []),
        ChangeEntry(version: "0.6.4", date: "27 Dec 2026", new: [
            "Breath & Cold can be a step: Cold Shower, Breathing or Apnea.",
        ], changed: [
            "The step card is calmer. Before: \"Step 1 of 8 · about 15 min left\" and a panel with the app's figures. Now: only the minutes left; the bars on top show where you are, the figures stay on the Board.",
            "The \"Next\" row on the iPhone. Before: the app and a second line under it. Now: only the app.",
            "After Done. Before: a green \"Add a note\" pill beside an outlined \"Not done\". Now: two small buttons of the same size, \"Note\" and \"Not done\", each with its sign.",
            "Your apps a step can open: 29 now, 30 before. PackTrack is Order Journey, and Apnea is part of Breath & Cold.",
        ], fixed: [
            "The PackTrack step and its tile. Before: they opened the old web page. Now: they open Order Journey, with its name and icon. Your steps change by themselves.",
            "An Apnea step. Before: it opened the retired app. Now: it opens Apnea in Breath & Cold.",
            "CountDown. Before: always the web page. Now: the real app as soon as its next version answers links; until then still the web page.",
        ]),
        ChangeEntry(version: "0.6.3", date: "26 Dec 2026", new: [], changed: [], fixed: [
            "\"Later\" on a reminder while the app is closed. Before: the app could be put to sleep before the new reminder was planned. Now: it is planned first.",
            "Notifications switched off in the system's Settings. Before: Settings here still showed the reminders as on and said nothing. Now: an orange line says so.",
            "Switching the reminders off no longer makes the screen wait.",
        ]),
        ChangeEntry(version: "0.6.2", date: "26 Dec 2026", new: [], changed: [], fixed: [
            "A tap on a reminder, or on its \"Later\" could crash the app on the iPhone or iPad. Before: the app told iOS \"done\" in a way iOS does not allow and was closed. Now: the walk opens, and \"Later\" plans it again.",
        ]),
        ChangeEntry(version: "0.6.1", date: "21 Dec 2026", new: [
            "Alongside can now be a step (amber, two people). Pick it in a step's app grid and put the step in any morning or evening list; the step opens Alongside. It needs Alongside 1.0.1 or newer, which has the link.",
        ], changed: [
            "Your apps a step can open: 30 now, 29 before.",
        ], fixed: []),
        ChangeEntry(version: "0.6", date: "21 Dec 2026", new: [
            "Three more of your apps a step can open: Order Journey (rose), Inventory (olive brown) and Backup Manager (slate grey; on Today or straight on a backup session). Pick them in a step's app grid and put the step in any morning or evening list.",
            "Ferment Log can now be opened from a step (amsfermentlog://). Before, its steps opened nothing.",
            "The Board is live. On top, a \"Now\" card says what happens next today: your next event and how long until it (\"Dentist in 42 min\"), rain or snow coming (\"Rain from 14:00\") and the next sunrise or sunset. It counts down by the minute.",
            "A progress card on the Board shows how far this part's walk-through is: a ring, \"4 of 7 done · Next: PARAGON\" and a button \"Start\" or \"Go on\" that takes you to Today.",
            "Body tiles from Apple Health: Steps (today, against yesterday), Move (active calories against your move goal) and Heart (resting pulse and HRV). Allow them once more in Settings › Sleep and body from Apple Health.",
            "A Daylight tile: hours of light today, sunrise and sunset, and how many minutes more (or less) than yesterday. It is worked out on your iPhone from the rough place the weather uses.",
            "\"Needs you\": when one of your apps says something waits for you (a jar is ready, a dose is overdue, items to decide), its tile says \"Needs you\", gets a white edge and moves to the top of the Board. Your own order stays as you set it underneath.",
            "Up and down since yesterday: tiles show a small arrow and the change, e.g. \"↑ +25 min\" on Sleep or \"↓ −1 jar\".",
            "Tap a tile with figures: a card opens with the figure large, the last 7 days as bars with day letters, a few lines of detail and a full-colour button to open the app.",
            "New tiles: Big 12S (with Big 12S 3.4: three good things today), Steps, Move, Heart and Daylight. They were added once at the end of both your Boards; hide any of them in Tiles.",
            "Figures from more of your apps (each with its own update): Financial Steward (Wealth, Budget), Triathlon Training (Training), Health Mgt (doses today), Ferment Log (jars) and Big 12S.",
        ], changed: [
            "A tap on a tile with figures now opens its card. Before, every tap opened the app; a tile that says \"Open\" still opens its app at once.",
            "\"Tomorrow at a glance\" now shows only on the evening Board; in the morning the Now card takes its place. Before, it showed on both.",
            "The app grid in a step now has 29 apps. Before, it had 26. The Board has 21 tiles to choose from. Before, it had 16.",
            "Settings: \"Sleep from Apple Health\" is now \"Sleep and body from Apple Health\" and asks again, for steps, calories and heart.",
        ], fixed: [
            "The Board now fetches its figures again whenever you come back to the app. Before, only when the Board was first opened.",
        ]),
        ChangeEntry(version: "0.5.1", date: "16 Dec 2026", new: [
            "A new app a step can open: Stop Complaining (your 21-day complaint-free challenge), purple. A step can open it plain, on the evening check (amsstop://evening), on \"I complained\" (amsstop://complained) or on Today.",
            "A new Board tile \"Complaint-free\" (with Stop Complaining 0.1): it shows e.g. \"7 of 21\", \"Longest run 4 days\" and a purple bar. Add it in the Board's tile chooser.",
            "When tonight's evening check is filled in Stop Complaining, a Stop Complaining step ticks itself.",
        ], changed: [
            "The app grid in a step now has 26 apps. Before, it had 25.",
            "A step ticks itself from another app's \"done today\" only when that app wrote it today. Before: a \"done\" from last evening could still tick this morning's step.",
        ], fixed: []),
        ChangeEntry(version: "0.5", date: "8 Dec 2026", new: [
            "Daily link check: once a day Walk Through asks your iPhone or iPad whether every app your plan opens still answers its link. If one doesn't (say it was removed, or an update lost its link), Today shows a red note: \"Not answering its link: Tracking.\" It goes away by itself once the app answers again.",
            "Tracking shares its count (with Tracking 2.5): the Habits tile and the Tracking step show e.g. \"4 of 6\" and \"Open: Workout, Reading\". When every habit of today is done, the Tracking step ticks itself.",
            "Tracking goes back by itself (with Tracking 2.5): tick the last open habit and Tracking counts down 3 seconds, then comes back here and the step is ticked.",
        ], changed: [
            "In a MORNING walk-through, a Tracking step now opens Tracking on Yesterday, so you fill in what last evening forgot. Before: it opened Today. Evening steps still open Today. If yesterday has nothing open, Tracking simply stays on Today.",
        ], fixed: [
            "The Tracking step now really opens Tracking on the right day. Before: Tracking did not answer its link (fixed in Tracking 2.4).",
        ]),
        ChangeEntry(version: "0.4.1", date: "8 Dec 2026", new: [
            "A new app a step can open: Instructions (your AMS Instructions app). Pick \"Instructions\" in a step's app grid; the step opens the app with its pink app icon.",
        ], changed: [
            "The app grid in a step now has 25 apps. Before, it had 24.",
        ], fixed: [
            "Instructions could not be opened from a step, because it had no link. It has one now (it needs Instructions from 8 Dec 2026 or later).",
        ]),
        ChangeEntry(version: "0.4", date: "8 Dec 2026", new: [
            "Plan is new. On top is \"Week\": all 7 days at a glance. Each day is a row with its morning walk-through (a yellow chip with the list name and the time) and its evening walk-through (a lilac chip). An empty place shows a dashed \"+ Add\". Tap a chip to pick its list and its time.",
            "Below the week: \"Your lists, and when they run\". Every list card shows its name, its time, its steps and its minutes, and the seven day letters M T W T F S S.",
            "A filled day letter means this list runs that day: a morning list in its morning, an evening list in its evening. Tap a letter to put the list on that day or take it off. If another list was there, it is replaced.",
                        "Settings is now the fifth tab at the bottom: Today, Board, Plan, History, Settings.",
            "The step card has a \"Back\" button (key B on an iPad keyboard). It goes one step back and takes back that step's Done or Skip.",
            "After Done, the green strip shows two clear buttons: \"Add a note\" (a pencil) and \"Not done\".",
            "Skip now asks \"Why skip?\" with four reasons: Busy, Not needed today, Later, Other. A button \"Skip the whole walk-through\" skips all the steps left with one reason and ends it.",
            "\"Add a step for today\" has a \"New step\" button at the top. A brand-new step made there is used for today and is also kept in the step library.",
            "Two new apps a step can open: Fantastical and Garmin Connect. In Settings, \"Calendar steps open\" picks Calendar or Fantastical; calendar steps and the Calendar tile follow.",
            "Board: 7-day lines now also on small tiles, and on Wealth, Habits, Sleep, Training and PackTrack (where their apps share the figures).",
            "Board and steps: your own apps show their real app icon instead of a symbol.",
            "How it works: a short new part \"Garmin sleep tip\". Last night's sleep only reaches Apple Health after Garmin Connect was opened. Walk Through cannot make Garmin sync by itself, so the ready-made morning lists start with a step \"Garmin Connect: sync last night's sleep\".",
            "New signs in How it works: yellow is morning, lilac is evening, a filled day letter means the list runs that day, a dashed \"+ Add\" is an empty place, and a real app icon means that app.",
        ], changed: [
            "Plan used to be a week grid of 14 cells with a list of lists under it. It is now the week of rows with chips, and list cards with day letters. Picking a list for a place is done with the chips and the day letters.",
            "Morning is yellow and evening is lilac everywhere: Today's big card, the step card, the Plan chips and list cards, and the Board's Morning / Evening switch. Before, both were violet or indigo.",
            "The gear on Today and on the Board is gone. Settings is a tab now.",
            "\"Copy a day\" is still there: touch a day's name in the week.",
            "iPad Board: 6 small tiles in a row. Before, it showed 3.",
            "The ready-made morning lists now start with the Garmin Connect sleep step.",
        ], fixed: [
            "Plan, Duplicate (touch and hold a list): pressing Cancel in the copy still kept the copy. Now the copy is only kept after Save.",
            "Plan, Ready-made: the same. A ready-made list is now only kept after Save.",
            "iPad Board showed only 3 small tiles in a row. It now shows 6.",
            "\"Add a note\" was hard to see after Done. It is now a clear button.",
            "The reason for a skip was easy to miss. Skip now asks a clear question.",
            "The iPad picture test stopped at the list editor's Cancel. Fixed.",
        ]),
        ChangeEntry(version: "0.3", date: "8 Dec 2026", new: [
            "Board: touch and hold a tile without moving your finger, and a small menu opens with \"Course\" and \"Open\". \"Course\" opens that app's course in the browser: a practice screen where you try every part without touching your own data.",
            "How it works starts with a line \"Course: learn it with a practice screen\" that opens Walk Through's own course.",
            "A new sign in How it works: the cap means \"opens a course\".",
        ], changed: [
            "Moving tiles still works as before: touch, hold and move your finger. The menu closes and the tile follows.",
            "Calendar, Weather and Apple Health tiles have no course (they are Apple's apps), so their menu only shows \"Open\".",
        ], fixed: []),
        ChangeEntry(version: "0.2", date: "8 Dec 2026", new: [
            "Pause: a walk-through under way can be paused. It then stays on offer for 12 hours, also after its time has passed, with a strip \"Paused at step 3 of 6\" and a \"Carry on\" button.",
            "Tapping a reminder now starts step 1 of that walk-through at once. If one is already under way, you land in it, and a paused one carries on.",
            "On a reminder, press and hold for \"Later: 10 min\", \"Later: 30 min\" or \"Later: 60 min\". The same reminder comes again after that time.",
            "A second, gentle reminder 20 minutes after the first, only when the walk-through has not been started. A switch in Settings turns it off.",
            "Two reminder sounds: a rising chime in the morning and a soft falling one in the evening.",
            "Days away: in Plan you add days with a first and a last day, both included. On those days there are no walk-throughs and no reminders, Today says \"Away until ...\", and History leaves them blank.",
            "Public holidays: when the switch in Plan is on, a Swedish public holiday walks Sunday's places. So do Midsummer Eve, Christmas Eve and New Year's Eve. Today shows the holiday's name. The switch is on to begin with.",
            "A step can now repeat: every time, every other week (starting this week or next week), or only on the first of its weekday in a month (day 1 to 7). A step that is not due is left out of that day's walk-through, its minutes and its reminder.",
            "Plan: tap a day's name in the week grid to copy its morning and evening (list, time and reminder) to other days. Quick buttons: Mon-Fri, Sat-Sun, All.",
            "Plan: \"Ready-made\" adds a finished list: Workday morning, Workday evening, Weekend morning, Weekend evening or Travel day. Steps you already have are used; missing ones are added.",
            "A list editor button \"Try it\" walks the list's step cards with Back and Next. Nothing is saved and no app opens.",
            "Board: a morning Board and an evening Board, one switch at the top. The evening Board shows the morning tiles until you change it.",
            "Board: each tile can be Small (a third of the row), Wide (two thirds) or Large (the whole row and taller). Choose it in the tile list. The iPhone has 3 columns, the iPad 6.",
            "Board: wide and large tiles show a small 7-day line for Calendar (events per day), Sleep (last 7 nights) and Weather (highest temperature).",
            "Board: a card \"Today at a glance\" (\"Tomorrow at a glance\" in the evening) with the next event, the weather and last night's sleep.",
            "Settings: a switch \"Example figures\" shows invented figures, marked \"Demo\", on tiles that have none yet.",
            "Figures from your other apps: Walk Through now reads a small file each app can leave for a tile. A file older than 36 hours is ignored. When the file says it was done today or that nothing is open, a step with that tile ticks itself.",
            "After Skip you can tap why: \"no time\", \"not needed\" or \"later\". The reason is kept in History.",
            "After Done you can add a short note, \"What I did\". It is kept in History.",
            "\"Add a step for today\": a step from the library for this day only, placed right after the current one. History marks it \"today only\".",
            "The step card says \"about 12 min left\", counted from the steps still open.",
            "When a walk-through is finished, the card shows how many minutes it took, and a button \"Write in your diary\" opens PARAGON's capture page.",
            "On an iPad with a keyboard: Return opens the app, Space is Done, S is Skip.",
            "Steps that tick themselves, or tick on your return, now give a soft tap in the hand.",
            "History: a Month and a Year switch. The year shows 12 small months, one square a day: green all ticked, amber part, grey skipped. Tap a month to open it.",
            "History: \"Minutes per walk-through, by week\" shows the last 6 weeks as bars. It is the average time from start to end of finished walk-throughs. One that took more than 3 hours is left out.",
            "History: \"Save History as a file\" shares a spreadsheet file with every step of every walk-through: day, part, list, step, app, state, reason and note.",
            "History: a step skipped 3 times or more in the last 30 days gets the hint \"Often skipped: make it optional?\" with a button \"Make optional\".",
            "Settings: \"Test all links\" lists your apps and asks the iPhone or iPad whether each one is there. A green tick says \"Opens\", a grey cross \"Not here\". An \"Open\" button tries the page for real.",
        ], changed: [
            "The Skip and Done buttons on the step card are now wide buttons low on the card, easy to reach with a thumb. Skip is on the left, Done on the right, as before.",
            "The top of the step card used to show the list's name; it now shows \"Step 2 of 6, about 12 min left\".",
            "Short version: its minutes now count only the steps that are due that day.",
            "A tile on the Board now opens the page that a step with that tile opens. If no step uses it, it opens the app's usual page, as before.",
            "Every tile now has the colour of its app. Budget is green like Wealth, and Sleep is amber.",
            "Plan: touch and hold a list to Duplicate it in one tap. The Duplicate button inside the list is still there.",
            "Reminders still come only for places that have a list. They now also skip days away, follow Sunday's list on public holidays, and count only the steps due that day.",
            "iPad, Plan: a step dragged from the library can now be dropped anywhere on the list, not only between two steps.",
            "The link amswalk://start now also carries on a paused walk-through. The links amswalk://done and amswalk://start work as before; other apps still need their own update to use them.",
            "The Board's tile list is now called \"Morning tiles\" or \"Evening tiles\", and has the size choice next to each tile.",
            "The weather figure now asks for 8 days instead of 2, for the 7-day line.",
            "\"Back to Walk Through\" buttons in PARAGON, Tracking, Magic Morning and Triathlon, Tracking's Today/Yesterday link, Magic Morning's Start button, and real figures from Financial Steward, PARAGON and Triathlon: Walk Through is ready to receive them; those apps get it in their own next versions.",
            "The saved file is now format 2 (new fields for repeats, days away, holidays, evening Board, tile sizes, notes, reasons and pause). An older file still reads, and nothing in it is lost.",
        ], fixed: [
            "On a new iPhone or iPad with no walk-throughs yet, the app stayed on \"Looking for your walk-throughs in iCloud\" until you pressed a button. It now opens by itself once iCloud has answered, or after 10 seconds; nothing can be overwritten, because a device holding nothing never writes.",
        ]),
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
