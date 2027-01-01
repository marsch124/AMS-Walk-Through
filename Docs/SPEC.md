# AMS Walk Through — specification, version 0.4.1 (build 5, 8 Dec 2026), with later sections up to 0.6.8

This document describes the code as it is in version 0.4.1. Sections 1 to 15 are the 0.1 text; section 16 lists what 0.2 adds or changes; section 17 lists what 0.4 adds or changes (0.3 added only the Board tile menu, 6.2); section 18 lists 0.4.1. A later section wins wherever it differs from an earlier one. Where the code and another part contradict each other, both are described and the clash is listed at the end under "Found while writing". Nothing real ever goes into this repository: every example, test and picture uses invented values.

## 1. What the app is for

AMS Walk Through takes its owner through his other apps, one by one, every morning and every evening. One press on Start begins a walk-through. Each step opens another app on the right page. Coming back to Walk Through ticks the step (when the owner really went away, 4.4). When the walk-through is finished the app says so and shows what comes next.

- One app for iPhone and iPad (iOS 26.0 and later). Bundle id `com.schabbauer.AMSWalkThrough`, display name "Walk Through", product name "AMS Walk Through". Version 0.1, build 1 (both live in `project.yml`; the build number is replaced by `Tools/release.sh`).
- The iPhone runs it in all four orientations; so does the iPad.
- The data lives in the owner's iCloud (one file) and on each device. GitHub holds only the code.
- No account, no server of its own. The only network call is the weather figure (section 12).
- The owner is not technical: all words in the app are plain English.

## 2. Words

| Word | Meaning |
|---|---|
| Step | One stop: an app, the page to open in it, one line saying what to do there, must or optional, about how many minutes, an optional tile. |
| Step library | All steps, in one shared collection. A list only points at steps, so changing a step changes it in every list. |
| List | A named walk-through ("Workday evening") made of steps in order. |
| Part of the day | Morning or evening. Only sorts lists in the place sheet; any list fits any place. |
| Place (also "slot") | One morning or one evening of one weekday. 14 places make the week grid. Key such as `2e` (Tuesday evening) or `7m` (Sunday morning). |
| Week grid | The 7 x 2 table that says which list each place runs, and at what time it reminds. |
| Walk-through (also "run") | One list walked on one day in one part. Stored as a `RunRecord`. |
| Tile | A small card with a figure, one line and a tiny picture, belonging to an app. 15 tiles. |
| Board | The tab that shows the chosen tiles, three across. |
| Must step | A step the Short version keeps. Shown with a star in Plan. |
| Short version | A walk-through of only the must steps of a list. |
| Ticked | A step that is done (by Done, by coming back, or by itself). |
| Ticked by itself | A step ticked because its tile said nothing was open in that app. |
| Skipped | A step the owner passed with Skip. |
| Tombstone | A removed record that stays in the file (with `deletedAt`) so the removal reaches the other devices. |

## 3. Data

### 3.1 The file `walk.json`

- One JSON file, `walk.json`, in the `Documents` folder of the app's iCloud container `iCloud.com.schabbauer.AMSWalkThrough` (container shown in Files as "AMS Walk Through", folder levels any, `NSUbiquitousContainerIsDocumentScopePublic` true).
- Written pretty-printed with sorted keys. Moments are written as ISO 8601 text with milliseconds and a Z ("2026-11-30T10:00:00.163Z"); reading also accepts moments without fractions. Every stamp is cut to whole milliseconds so a record read back equals the one in memory.
- Days are kept as text `yyyy-MM-dd`, read in the device's own calendar and time zone, so nothing shifts later.
- Top level: `format` (number), `steps`, `lists`, `runs` (lists of records), `week` (one object), `board` (one object).
- `WalkData.currentFormat` is 2 since 0.2 (it was 1; see 16.9). Rule in the code: a new stored field anywhere raises the format number by one in the same version.
- A file with a higher format than the app knows is "from a newer version": it is shown but never written over (3.6).
- The file is also kept per device as `walk-local.json` in Application Support / `AMSWalkThrough` (3.5).

### 3.2 Reading rules (tolerant)

- A missing key gets its default; an unknown key is ignored; a `null` counts as missing. So a newer or older file always reads.
- A key that is there with the wrong kind of value makes that one record unreadable. An unreadable record in `steps`, `lists` or `runs` is kept exactly as it is (as raw JSON) and written back untouched. It is not shown. Settings and the first screen say "N entries in the file could not be read. They stay untouched in the file and are not shown."
- If a whole key holds something that is not a list, it is kept whole as one unreadable entry.
- Only an entry that cannot even be kept (a number no computer number can hold) makes the whole file damaged (3.6).
- An unknown value of `part` reads as evening; an unknown `state` reads as open.

### 3.3 Records

Every record (Step, List, Run) carries `id`, `meta` and its own fields. `meta` = `createdAt`, `modifiedAt`, `deletedAt` (nil when alive). Ids are a prefix plus 12 characters of a UUID (`step_`, `list_`).

**Step**

| Field | Meaning | Default |
|---|---|---|
| `title` | The big words on the card ("PARAGON", "Diary in PARAGON"). | "" |
| `line` | One line: what to do there. | "" |
| `app` | Key in the app catalog (section 9). "" = another app of his own choosing, or no app. | "" |
| `link` | The address that is opened. "" = nothing to open, a step you only tick. | "" |
| `must` | Must step (kept in the Short version) or optional. | true |
| `minutes` | About how long it takes. | 1 |
| `tile` | Key of the tile shown on the card (section 8). "" = none. | "" |
| `symbol` | SF Symbol for a step that does not take the app's own. "" = from the catalog. | "" |
| `colour` | Hex without # for the same case. "" = from the catalog. | "" |

Shown symbol = `symbol`, else the app's symbol, else `checkmark.seal.fill`. Shown colour = `colour`, else the app's colour, else `6B5B95`. The words on the main button ("open words"): no link = "Done"; else "Open <app name>"; if the app name is empty, "Open <step title>"; if that is empty too, "Open".

**List (`WalkList`)**: `name`, `part` (morning or evening; default evening), `stepIDs` (ordered ids of steps). A step id whose step is removed is left out when the list is read (`steps(of:)`), but stays in `stepIDs` until the list is saved from the editor. A step that stands twice in a list is walked once (4.2), and the editor never adds a step twice.

**Week plan (`WeekPlan`, one object, changed as one thing)**
- `lists`: slot key to list id. A slot without an entry has no walk-through.
- `times`: slot key to minutes after midnight (20:30 = 1230). Default when missing: 07:00 (420) for a morning, 20:30 (1230) for an evening.
- `quiet`: slot keys whose reminder is switched off.
- `modifiedAt`.
- A slot reminds when it has a list and is not in `quiet`.

**Board plan (`BoardPlan`, one object)**: `tiles` (ordered tile keys; default all 15 in catalog order), `modifiedAt`.

**Walk-through (`RunRecord`)**
- `id` = `<day>-<m|e>`, for example `2026-12-08-e`. One per day and part, so two devices meet in the same record.
- `day`: the day the place belongs to (an evening walked after midnight and before 03:00 belongs to the day before).
- `part`, `listID`, `listName` (the name as it was that day), `results`, `short` (Short version used), `startedAt`, `endedAt` (nil until finished).
- Each result (`StepResult`): `stepID`, `title`, `app` (both as they were that day, the library may change later) and `state`.
- States: `open` (not reached, or taken back), `done` (came back from the app, or Done), `selfDone` (ticked by itself), `skipped`. "Ticked" = done or selfDone.
- `endedAt` is set the moment nothing is open (kept if already set) and taken away again when a tick is taken back.

### 3.4 Merging two copies

- Per record: the newest `modifiedAt` wins. A record only one side has is kept. Order: the first copy's order, then the second's new ones.
- Two different versions with exactly the same time are settled the same way on every device (by comparing their one-line JSON text, the larger text wins), never by which copy came first.
- Week plan and board plan: the whole object with the newer `modifiedAt` wins (no field-by-field merge).
- `format` = the higher of the two.
- Unreadable entries of both copies are joined; equal ones are kept once.
- A merge is made at every load and before every write, so nothing a device changed is lost by a read.

### 3.5 Where the data is kept and what is written when

1. **This device's own full copy** `walk-local.json`, outside iCloud. Read first at every start and written at every save. It lets the app work offline, also when iCloud has moved the shared file off the device. Not used by the test modes.
2. **The shared file** `walk.json` in iCloud (`Documents` folder of the container). If iCloud is not available the shared folder is the same local folder (`Application Support/AMSWalkThrough`).
3. **Safety copies** in `Safety copies` next to the shared file (section 3.7).

A change is applied in memory at once and saved after a pause of 0.4 seconds (a new change restarts the pause). A save: writes the local copy; then, only if the shared file has been read (or is known not to exist), merges with what is in the file and writes it. The written bytes are checked first: they must decode again and hold the same number of every kind of record as in memory; otherwise nothing is written and the problem "The file could not be checked after encoding." is shown. The write is atomic with file protection "complete unless open".

The app also reads the file again whenever another device changes it (file watcher and an iCloud query), merges iCloud's "conflict copies" (two devices wrote at the same moment) into its data and clears them (a conflict copy that cannot be read yet stays; one that is damaged is parked), and tries again every 20 seconds after a save that could not be completed.

### 3.6 Protection rules (what happens when something is wrong)

| Situation | What the app does |
|---|---|
| A new device with nothing on it and an iCloud file not yet found | State "looking": nothing is written. First screen shows "Looking for your walk-throughs in iCloud …". The state stays until the file shows up, or until the owner presses "Start without waiting" on Today (a button shown only in this state). |
| A file that holds nothing (no record of any kind, week plan and board never set) | Never written: it could only replace something. |
| The shared file exists but is not downloaded yet / cannot be read now / is locked | State "waiting". Notice: "Waiting for iCloud: your data exists but has not been fetched to this device yet. What you change is saved here and sent on as soon as the file can be read." Changes are kept in the device copy and sent when readable. A download is started. |
| The shared file is damaged (cannot be decoded) | Its bytes are parked untouched as `Could not be read <fingerprint>.json` in Safety copies (once per content). State "damaged". Notice: "The shared file could not be read. It is kept untouched under Safety copies. What you change is saved on this device until you restore a copy." Today shows a button "Carry on with this device" (only in this state): the device then goes on with what it holds and writes it. Restoring a copy is the other way out. |
| The file was damaged since this device last read it, at the time of a write | Its bytes are parked first, then this device (which holds everything from its last good read) writes. |
| The file is from a newer version of the app | No change is accepted (`update` does nothing), nothing is written, no safety copy or restore is made. Notice: "A newer version of the app saved your data. Update this device first." |
| iCloud Drive is off for the app (the file is not in "Mobile Documents") | Works on this device only. Notice: "Saved on this device only: iCloud Drive is not on for the app." Settings: "On this iPhone only — iCloud is off" (on an iPad every such sentence says "iPad"). When it is on again, the device's own file is merged into the shared file and the old file is kept in Safety copies as `Saved without iCloud <moment>.json`. |
| The Apple account of iCloud changed since the last start | The old local copies are renamed `From another iCloud account <moment> <name>` and are NOT merged into the new account's data. Notice: "This device changed iCloud account. What it held for the previous account is set aside and was not moved over." |
| iCloud has a newer version not yet on the device | Writing waits: the download is started, "Changes are waiting to be sent to iCloud." is shown, retried every 20 seconds. |
| The file is there but not readable at write time | Same waiting; the change is stored on this device. |
| A save fails | The text of the problem is kept (`saveProblem`) and retried; cleared when a save works. Today shows a red strip "Not saved: <problem>" (`today-save-problem`) while it is set. |
| Some entries cannot be read | They stay in the file; notice "N entries in the file could not be read…". |

The notice (`storageNotice`) is shown as a strip at the top of Today (and, as the first line of the "Your data" card in Settings, in place of the cloud line) in this order of priority: looking, waiting, damaged, then (when ready) newer version, device only, account changed, unreadable entries, waiting to share.

Removed records are never purged: tombstones stay for good, so an old device can never bring a removed record back.

### 3.7 Safety copies

- Folder `Safety copies` beside the shared file; files end in `.json`.
- **Daily copy** `Daily <yyyy-MM-dd>.json`: made after a save, if none exists for today and the data is not empty. The newest 60 daily copies are kept; older ones are deleted.
- **Manual copy** `Copy <moment>.json`: Settings, "Make a copy now". Kept (never pruned).
- **Before restore** `Before restore <moment>.json`: made before every restore if the data is not empty. If this copy cannot be made, the restore does not happen. Kept.
- Other files that can appear: `Could not be read <fingerprint>.json`, `Saved without iCloud <moment>.json`.
- Every copy is read back and must decode and hold the same number of every kind of record; otherwise it is deleted and counted as failed. No copy is made while the data is from a newer version.
- A moment in a file name is like `2026-11-09T13.07.08` (colons replaced by points).
- **Restore** (Settings, Safety copies, Restore): everything is put back as it was in the copy. Each restored record is stamped "now", so it wins over the newer versions other devices still hold; every record that exists now but not in the copy is removed with a tombstone (counted, not silent); the week plan and board are stamped "now" too. A copy from a newer version cannot be restored. Afterwards reminders are planned again.

## 4. Rules with exact numbers

### 4.1 Which place is now

- From **15:00** the evening is the place on offer (14:59 is still morning).
- From **03:00** to 14:59 it is the morning.
- Before **03:00** the night still belongs to the evening before: 01:30 on Wednesday is "Tuesday evening", with the day of Tuesday.
- Weekdays: Monday = 1 ... Sunday = 7.
- The place after Tuesday morning is Tuesday evening; after Tuesday evening it is Wednesday morning (day plus one); after Sunday evening it is Monday morning.
- A walk-through still under way stays on screen for one more hour: when the clock has moved on to the next place (15:00 for a morning one, 03:00 for an evening one), Today still shows the place before while its walk-through has an open step and was last changed less than 1 hour ago (`WeekClock.shown`, `grace` = 3600 s). Once the new place has a walk-through of its own, that one is shown.
- The app uses the clock given by `-demoTime` in test mode, else the real one.

### 4.2 A walk-through while it runs

- **Start**: takes the steps of the list in order (steps that are removed are left out; a step that stands twice in the list is walked once, at its first place). Short version: only must steps. A list with no steps does not start: "“<list>” has no steps yet. Add some in Plan." After the start, steps whose tile says nothing is open tick by themselves (4.3).
- **Current step**: the first step still open. **Next step**: the next open one after it.
- **Place** ("Step 2 of 6"): the 1-based position of the current step; when finished, the total.
- **Tick** (Done, or coming back): state done. **Skip**: state skipped. **Not done**: back to open (a tick or a skip is taken back). Changing a state to the same state does nothing. Every change sets the record's `modifiedAt`.
- **Finished**: no step is open. `endedAt` is set then.
- **Start over** (Today, with a confirmation): the walk-through of this place is removed with a tombstone, so another list (or the same) can be started. The ticks of this part are taken away.
- A walk-through started at 20:31 belongs to the place and day of the moment of the start.

### 4.3 Ticking by itself

When a step comes up and it has a tile and that tile's current reading says "nothing open", it is ticked by itself (state selfDone) and the next step is looked at, repeatedly. This is done after Start, after every Done / Skip, after coming back to the app, and after the tiles are read again. It is not done after "Not done": the step taken back is kept open for the rest of that walk-through on this device (it does not tick itself again, also not after the tiles are read again). In 0.1 only the Calendar tile can say "nothing open" from real figures (no events that day: "Free · nothing tomorrow").

### 4.4 Coming back

- When a step with a link is opened (main button), the app remembers on the device only: which step, which walk-through, when, and whether this app really left the screen since (it went to the background).
- When the app is in front again (becoming active, or at start): the remembered step is ticked (done) only when all of these hold: it belongs to the walk-through of this place (the same walk-through); the app really went to the background after the step was opened (a system question over the app, or a pull-down, does not count); the time since opening is **at least 3 seconds and at most 3 hours** (`ReturnRule`); and the step is still open. Coming back sooner than 3 seconds, or after more than 3 hours, does not tick.
- Either way the memory is cleared when the app is in front again, so nothing old can tick later.
- The iPhone cannot say what happened in the other app, so the rule is about time and leaving the app only.
- If the step is not open any more, or belongs to another walk-through, nothing is ticked.
- If the address cannot be made: "The address of “<title>” cannot be read. Change it in Plan." If the system says the app did not open: "<app> did not open. Open it yourself, then come back and press Done." and the memory is cleared.
- A step with no link: the main button is "Done" and ticks at once.

### 4.5 Reminders

- Switched on in Settings (this iPhone only). When on, the app plans local notifications for the next **7 days** (today and the 6 days after: 14 at most), planned again after every change of the data (a walk-through started or ticked, the week plan, a list or a step changed, also a change arriving from another device) and whenever reminders are switched on or off or a copy is restored.
- Planning replaces: every pending notification whose id starts with `walk.` is removed, then the new ones added. Id `walk.<day>-<m|e>`, one per day and part, so planning again never doubles.
- A slot gets **no** reminder when: it has no list (or its list is removed); it is in `quiet`; its time today is not later than now; a walk-through of that day and part already exists (started or finished; a removed one does not count); its list has no steps.
- The time is the slot's time (default 07:00 morning, 20:30 evening). Fired once, at that minute, not repeating.
- Title "Morning walk-through" or "Evening walk-through". Body "<list name> · <N step(s)> · about <M> min" (all steps, not the short version). Sound: default.
- Switching off removes all pending notifications of the app. Reminders are never planned in `-demo` or `-uiTesting`.
- The permission for notifications is asked once, when the owner switches reminders on (4.8 / section 12). If he says no, the switch goes back off and a note says "Notifications are switched off for Walk Through in the iPhone's Settings."
- A reminder time is limited by the place: morning 03:00 to 14:59, evening 15:00 to 23:59 (the time picker in the place sheet allows nothing else; a stored time outside is moved to the nearest limit when the sheet opens).

### 4.6 The month view

One mark per morning and evening of every day of the month shown.

| Mark | Drawn as | When |
|---|---|---|
| Full | green filled circle | a walk-through exists and every step is ticked |
| Part | amber half-filled circle | some steps ticked, not all |
| Skipped | grey ring | a walk-through exists with no step ticked; or none exists but it counts as skipped (below) |
| None | nothing drawn | no walk-through and nothing planned or not counted; the future; a walk-through with no steps; a walk-through still going on in the current place with nothing ticked yet |

A place with no walk-through counts as **skipped** only when all of these hold: it has a list in the week grid (the list is not removed); it is in the past; and the day is on or after the day of the very first walk-through ever recorded (before that the month is blank). In the past means: an earlier day, or this day's morning when the current place is the evening. The evening of today, or any place of the future, is never skipped. A walk-through still going on (not finished, today's current place) that has nothing ticked shows no mark rather than skipped.

The week grid used for the check is the one that is current now, not the one of that day.

### 4.7 Skipped most

- Looks at walk-throughs with `day` from **today minus 30 days up to and including today** (not removed).
- A step counts once for each walk-through in which it is skipped, and also when it was left open in a walk-through whose day is before today.
- Steps are told apart by title plus app, as stored that day.
- Sorted by times, most first, then by title; the first **5** are shown. No counter that falls to zero, no streaks.

### 4.8 Tiles read from the iPhone (see section 8 for the table)

- Evening tiles look at the day **after the walk-through's day**, also after midnight (at 01:00 on Wednesday the evening place is Tuesday's, so it reads Wednesday); morning tiles look at the walk-through's day itself. The words "tomorrow" / "today" in a figure line follow.
- Calendar: all events of that day, from every calendar. 0 events = figure "Free", line "nothing today|tomorrow", nothing open = true. Otherwise "1 event" / "N events"; line "first HH:MM <title>" of the earliest timed event; if there are only all-day events "all day: <title>". Small picture: a strip from 06:00 to 22:00 (16 hours) with a block per timed event.
- Sleep: the minutes asleep in the night that ended on the morning of the walk-through's day (from 15:00 the day before to 15:00 of that day), from Apple Health (all "asleep" values; overlapping sources are counted once). Figure "6 h 20"; line "last night · goal 6 h"; a bar of minutes against the goal of **360 minutes (6 h)**, full at the goal. No sleep found: no figure, the tile shows "Open".
- Weather: low and high of the day, whole degrees with a real minus sign ("−2° / 3°"). Wet hours = hours with at least 0.2 mm of precipitation. Line "rain|snow <first hour>–<last wet hour + 1>" (snow when snowfall is above 0 in a wet hour), else "dry today|tomorrow". A strip from 06:00 to 22:00 with a block for each run of following wet hours.
- Tiles are read when: the Board appears, the app becomes active, a permission is given, a place is found. The "Updated HH:MM" on the Board is the time of the last reading, whatever it found.

## 5. Navigation and look in general

- (Changed in 0.4, see 17.2: five tabs, Settings last, no gear.) Four tabs, in this order: **Today** (`figure.walk`, violet), **Board** (`square.grid.3x3.fill`, amber), **Plan** (`calendar.day.timeline.left`, indigo), **History** (`circle.grid.3x3.fill`, raspberry). The tab tint follows the tab.
- (Gone in 0.4.) A gear (blue circle, 34 x 34, id `settings-button`) on Today and on the Board opens **Settings** as a sheet (on iPad a full page-size sheet, so the guide and its pictures have room). There is no gear on Plan or History.
- Links from other apps: section 10.
- Launch arguments: section 11.
- iPad: Today, Board and Plan use the wide layout (horizontal size class "regular"); History and Settings are centred at most 640 wide.

### 5.1 The look rules

- Every part has its own colour for headings, buttons and marks: Today violet `6A4FC4`, Board amber `D9821F`, Plan indigo `4F5BD5`, History raspberry `B8336A`, Settings blue `2F6FB7`. Done tick green `2E9E5B`. Skipped grey `8A8794` (always a grey arrow in a circle, `arrow.right.circle.fill`, also on the Skip button). Some ticked amber `E0A21A`. Warning red `D64545`. No teal anywhere. No grey main button.
- Page background: `F4F1EA` by day, `14121B` by night. Card: white by day, `211E2B` by night. A "wash" (a card tinted in a colour): the colour at 14 percent by day, 28 percent by night. Words in a colour on the page ("ink"): the colour itself by day, mixed 45 percent with white by night.
- Tight spacing: page edge 8 pt, gap between cards 6 pt, corner radius 16 pt. Rows as tall as their words (list rows 40 pt minimum in the tile chooser; week-grid cells 40 pt minimum; Board tile exactly 112 pt high). Apple's standard text sizes.
- **IconBadge**: a white SF Symbol, half the badge size, semibold, on a full-colour rounded square of corner 0.28 x size. Default size 36. Other sizes in use: 30 (tile choice in the step editor, rows of a day in History), 32 (tile chooser, signs list), 44 (welcome, nothing planned). The gear is a 34 pt circle, not an IconBadge.
- **Main button**: full width, headline text, white on the part's colour, vertical padding 11, corner 13, a little faded while pressed. Always full colour. On the start card and the step card the main button is white with the card's colour as text.
- Every page where the owner changes something has Cancel and Save (or Done); Escape is Cancel (`cancelAction` keyboard shortcut on Plan's place sheet, list editor and step editor).
- Big cards: start card corner 24, padding 14, violet; step card corner 26, padding 14, minimum height 440, in the app's colour, symbol 42 pt in an 88 pt translucent circle; finished card corner 24, green.
- Each app keeps ONE colour (from the catalog); lists get one of 8 palette colours by a fixed hash of their id: `E8604C`, `7A5AF8`, `E58A2E`, `2E9E5B`, `D9506E`, `3F7FE0`, `C2378A`, `A0673A`.
- Icons are Apple's SF Symbols (new-app rule of 29 Nov 2026). The app icon is a separate hand-drawn file (`App/Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png`, made by `Tools/make-icon.swift`).

### 5.2 Signs and their one meaning

The list that How it works shows ("Signs in this app", the 15 `Sign(...)` rows of `Guide.swift`; this table matches it exactly):

| Sign | Symbol, colour | Meaning |
|---|---|---|
| Green tick in a circle | `checkmark.circle.fill`, `2E9E5B` | This step is done. |
| "Ticked by itself" | `checkmark.circle`, `2E9E5B` | Under a tick: nothing was open in that app. |
| Grey arrow in a circle | `arrow.right.circle.fill`, `8A8794` | This step was skipped. |
| Dotted ring | `circle.dotted`, `8A8794` | A step the walk-through never reached. |
| Row of short bars | `minus`, `2E9E5B` | One bar a step: green ticked, grey skipped, coloured now. |
| One colour for each app | `paintpalette.fill`, `D9821F` | An app has the same colour on every screen. |
| Star | `star.fill`, `4F5BD5` | A must step. The Short version keeps it. |
| Sunrise | `sunrise.fill`, `4F5BD5` | The morning place of a day. |
| Moon with stars | `moon.stars.fill`, `4F5BD5` | The evening place of a day. |
| Plus in a dashed box | `plus`, `4F5BD5` | Week: nothing is planned here. Tap it to pick a list. |
| Crossed-out bell | `bell.slash.fill`, `8A8794` | Week: this place has no reminder. |
| Full circle | `circle.fill`, `2E9E5B` | Month view: every step was ticked. |
| Half circle | `circle.lefthalf.filled`, `E0A21A` | Month view: some steps were ticked. |
| Grey ring | `circle`, `8A8794` | Month view: planned, but nothing was ticked. |
| No mark at all | `square.dashed`, `B5B2BE` | Month view: nothing was planned. |

Other marks the screens use (not in the list above; see Found while writing):

| Mark | Where | What it means there |
|---|---|---|
| A time (20:30) under the list name | Week grid | The reminder time of that place. |
| Coloured outline around a step | Today (iPad list, up-next rows) | The step that is up now. |
| Tick badge on a step's icon | Step rows | Ticked. A grey arrow badge (`arrow.right.circle.fill`) = skipped, and the icon turns grey. |
| Cap (`graduationcap.fill`) | Board tile menu, How it works | Opens a course: a practice page in the browser (0.3). |
| "Shown" with an eye (`eye.fill`) / "Show" with a crossed-out eye (`eye.slash`) | Tile chooser | The tile is on the Board / is not. |
| Plus in a coloured circle | Step library when picking | Add this step to the list. A tick instead = already in the list. |
| Thin raspberry outline around a day | History | Today. |
| Open lock (`lock.open.fill`) with "Allowed" / "Asked" | Settings | The permission was given / was asked. |
| Info circle in a coloured strip | Top of Today | A note about saving or iCloud (blue strip) or a problem, also "Not saved: ..." (red strip). |
| Bed (`bed.double.fill`) | Sleep tile, Settings row | Sleep. |

## 6. Screens

All identifiers are accessibility identifiers used by the screen tests. Ids with `<...>` are filled in (`<key>` = a tile key, `<id>` = a record id, `<slot>` = a slot key such as `2e`).

### 6.1 Today (`today-screen`)

The title row shows the symbol of the part (sunrise or moon), the place name (`today-title`: "Tuesday evening") and the gear. Below: the storage notice strip when there is one (blue), the problem strip when one is set (red, `today-problem`), then one of the states below. Which place is shown follows 4.1 (a walk-through under way stays one more hour). The state is chosen in this order: welcome; running or finished; start card; nothing planned.

Above the states, when they apply: **Start without waiting** (`today-start-without-waiting`, small bordered button) while the app is still looking for the file in iCloud; **Carry on with this device** (`today-keep-this-device`) when the shared file is damaged; a red strip "Not saved: <problem>" (`today-save-problem`) after a failed save.

On iPad the content is at most 980 wide.

**a) Welcome** — when there are no steps and no lists (removed ones do not count).
- "Welcome to Walk Through", a 44 pt badge, two lines of words.
- "Start with examples" (`welcome-examples`, violet; switched off and half faded until the data file is ready, i.e. not while looking, waiting or damaged): merges the example steps and lists (section 7) into the data. The sample has 17 steps, 5 lists and a filled week grid (7.1).
- "Start empty" (`welcome-empty`, indigo): goes to the Plan tab; nothing is created.

**b) Start card** — a list is planned for this place and no walk-through of this place exists.
- Violet card: list name (large), "N steps · about M min", the **Start** button (`today-start`, white, play symbol).
- **Short version · N steps · M min** (`today-short`, translucent white) only when the list has at least one must step and at least one optional step.
- Below the card: one row for each step (icon in the app's colour, title, line, and the figure and tiny picture of the step's tile if it has figures).
- "Walk another list now" menu (`today-other-list`): every other list that has steps; picking one starts it at once for this place, for this one time (the week grid is unchanged).

**c) Nothing planned** — no list for this place.
- "Nothing planned for <place>." with the part's badge.
- "Pick a list in Plan" (`today-pick`, indigo): goes to the Plan tab.
- The same "Walk another list now" menu (`today-other-list`) when any list has steps.

**d) Running** — a walk-through of this place exists and has an open step.
- The progress bar (one short capsule per step; the spoken label "N of M steps behind you").
- When a step was just ticked (Done, or coming back): a green strip "<title> ticked" with **Not done** (`run-not-done`) sits above the step card. Not done takes the tick back and keeps the step open (4.3). The strip disappears when another action is taken, or when the step is no longer ticked.
- On iPhone: the **step card** and, below, one "Next · <title>" row (only when a next step exists). On iPad: the step card on the left (at most 560 wide) and the list of all steps with their states on the right (at most 400 wide); there is no "Next" row on iPad.
- Step card (colour of the step): "About X min left" (`run-place`), a big symbol, the title (`run-title`, at most 2 lines), the step's line, then the main button (`run-open`: "Open <app>" or "Done"). Under it: **Skip** (`run-skip`, grey-arrow-in-a-circle symbol) at the left and, only when the step has a link, **Done** (`run-done`, tick symbol) at the right.
- Main button: if the step has a link, it opens the address and waits for the return (4.4); if not, it ticks the step.
- Done ticks the step without opening anything. Skip skips it. After every action, steps whose tile says nothing is open tick by themselves.
- **Start over** (`run-start-over`, small grey): asks "Start this walk-through over?" with "The ticks of this <morning|evening> are taken away." Buttons "Start over" (destructive) and "Keep going".

**e) Finished** — no open step.
- Green card: big tick, "Done for this morning" or "Done for tonight" (`finished-title`), "N of M ticked" (when nothing is skipped) or "N ticked · K skipped", the list name.
- Every step with its state. A row that is ticked or skipped has **Not done** (takes it back and keeps it open; the walk-through is running again).
- A self-ticked row says "ticked by itself"; a skipped row says "skipped".
- "Up next · <next place>" row (when the next place has a list): the list name and the reminder time (the time shown is the place's time, also when its reminder is off).
- "Start over" (no identifier), with the same confirmation.

Today's step rows (`StepRow`): a large badge in the step's colour with a tick badge when ticked or a grey arrow badge when skipped; the second line is the step's line, or "ticked by itself" / "skipped"; at the right the figure and picture of the tile (if it has figures) or "Not done".

### 6.2 Board (`board-screen`)

- Header: the Board symbol, "Board", "Updated HH:MM" (`board-updated`, only after the first reading), **Tiles** (`board-choose`, amber capsule), the gear.
- A notice strip (red) after a failed open: "<tile> cannot be opened from here yet." (the app has no address) or "<app> did not open. It may not be on this device, or it has no link yet."
- The tiles in the chosen order: three across on iPhone, as many as fit (at least 150 wide each) on iPad. Each tile (`tile-<key>`): full colour of the tile, name at the top left, then either figure (large), one line (2 lines at most) and the tiny picture at the bottom, or, when the tile has no figures, the app's symbol large and the word "Open". Spoken: "<name>: <figure>, <line>" or "<name>: no figures yet, opens the app".
- **Tap** opens the tile's app on its first page (the first address of the app in the catalog). **Touch and hold, then drag** onto another tile moves it there at once (the tiles slide); letting go saves the order.
- **Touch and hold without moving** (0.3) opens a context menu: "Course: learn <app name>" (`graduationcap.fill`, id `tile-course-<key>`, only when the tile's app has a course) opens the app's course (`AppCatalog.courses`, claude.ai addresses taken from the Apps Overview list `Tools/catalog.py`) in the browser; "Open" (`arrow.up.right.square`) does the same as a tap. Moving the finger while holding closes the menu and starts the drag, as on the Home Screen. Calendar and Weather (Apple's apps) have no course. A data test checks every AMS tile app has a claude.ai course and the Apple ones none.
- Hint line (`board-hint`): "Tap a tile to open its app. Touch and hold for its course. Touch, hold and move to drag it to another place."
- The tiles are read again when the Board appears.

**Tiles chooser** (sheet, id of rows `tiles-row-<key>`): a list "On the Board" (footer "Touch and hold a row, then drag it up or down.") and, when any are hidden, "Not shown". Each row: 32 pt badge, name, a grey line — "figures from this iPhone" ("…this iPad" on an iPad; Calendar, Sleep, Weather), "web app · opens only" (PackTrack, CountDown), "opens the app · figures come later" (all others) — and "Shown" (eye, amber) or "Show" (crossed-out eye, indigo). A tap toggles the row (a tile that is switched on again goes to the end). **Cancel** (`tiles-cancel`) throws the change away; **Save** (`tiles-save`) saves the set and the order.

### 6.3 Plan

(0.4: the Week block and the Lists block described here were redesigned; see 17.3. The place sheet, list editor, step library and step editor below still hold.)

**iPhone** (`plan-screen`): a navigation stack titled "Plan" with three blocks in a scroll: **Week**, **Lists** (with **New list**, `plan-new-list`), and the **Step library** row (`plan-library`, with the number of steps). The library opens as a page; a list opens the list editor as a full page over Plan (full-screen cover) with Cancel and Save.

**iPad**: three columns side by side — left 34 percent (Week and Lists), middle (the open list, or "Pick a list on the left, or make a new one."), right 32 percent (the step library, always showing its heading "Step library"). A list row selects the list (outlined in its colour). The library's plus buttons add to the open list; with no list open, the plus buttons do nothing (and no plus shows as a tick). Rows adapt to the column: when a step row or a list row is too narrow for its words on one line, the star, minutes and "in N lists" (or the places) go under the words and the name may take two lines; in the week grid a list name may take two lines; in the list editor "Duplicate list" and "Remove list" stand one under the other when they do not fit side by side.

**Week grid** — 7 rows (Mon ... Sun), each with a morning cell and an evening cell (`week-cell-<slot>`). A filled cell: the part's symbol, the list name, and the reminder time (HH:MM) or a slashed bell when the reminder is off; coloured with the list's palette colour; outlined stronger when it is the open list (iPad). An empty cell: dashed outline, the part symbol and a plus. A tap opens the place sheet. Spoken: "<place>, <list>" or "<place>, empty".

**Place sheet** (`place-sheet`, medium or large, title = place name):
- "Which list": every list, lists of this part first, each sorted by name; a row shows the part symbol in the list's colour, the name, "N steps · about M min", and a tick on the chosen one (`place-list-<id>`). Any list can be picked for any place.
- "No walk-through" (`place-none`): the place gets no list (its time is forgotten).
- "New list for this place only" (`place-new-list`): makes a list named like the place ("Tuesday evening"), with the part of the place, empty, puts it in the place and opens the list editor.
- "Reminder" (only when a list is chosen): a time picker (default: the place's time) limited to the part: **03:00 to 14:59** for a morning place, **15:00 to 23:59** for an evening place; the note "Morning walk-throughs are on offer until 15:00, evening ones from 15:00."; and the "Remind me" switch.
- **Cancel** (`place-cancel`) and **Save** (`place-save`). Save: clears the place's quiet mark; with a list: saves the list and the time, and marks the place quiet if "Remind me" is off; without a list: removes list and time. The whole week plan is stamped "now" (the whole plan wins between devices). Reminders are planned again.

**Lists** — all lists sorted by name; a row (`plan-list-<id>`): part symbol in the list's colour, name ("Untitled list" if empty), "N steps · about M min", and "not used" / "1 place" / "N places". **New list** makes a draft "New list" (evening, no steps) and opens it in the editor; nothing is stored until Save (Cancel throws it away; on iPad Cancel on a new draft closes it). "New list for this place only" in the place sheet still stores its list at once.

**List editor** (iPhone: a full page "Edit list" over Plan with Cancel `list-cancel` and Save `list-save` in the bar; iPad: the middle column with Cancel and Save buttons above). It works on a draft: Save writes it, Cancel throws the draft away (on iPad it reloads the saved list). On iPad, tapping another list while the open one has unsaved changes asks "Save the changes to “<name>”?" with **Save**, **Discard changes** and **Keep editing**.
- Name card: badge in the list's colour, field "List name" (`list-name`), a segmented Morning / Evening picker.
- "Steps · touch and hold to move": the steps in order (`list-step-<id>`), each a row in the step's colour (badge, title, line, a star if must, "N min"). Drag to reorder. Tap opens the step editor. Swipe left removes the step from this list ("Remove from list"; the step stays in the library).
- Footer: "N steps · about M min · Short version K steps".
- iPhone only: **Add steps** (`list-add-steps`) opens the library as a picker (title "Add steps", Done button); a step already in the list shows a tick. iPad: a dashed strip "Drop a step here, or tap + in the library" — a step can be dragged from the library onto it, or added with the plus.
- **Duplicate list** (`list-duplicate`): makes "<name> copy" with the same part and steps (not placed in the week) and opens it.
- **Remove list** (`list-remove`, red): asks "Remove “<name>”?" with "It is used in N places. Its steps stay in the library." and "Remove". Removing makes a tombstone and takes the list out of every place of the week grid. A walk-through already recorded keeps its list name.
- Save: trims the name; an empty name becomes "Untitled list"; a step that appears twice is kept once. Fields the owner did not change are taken from the stored list when another device changed it meanwhile. A step that was removed from the library is dropped from the draft when it is opened. A list removed on another device is never brought back: Save then shows "This list was removed on another device." and writes nothing. Reminders are planned again after Save.

**Step library** (`library-screen`; title "Step library", or "Add steps" when picking): search field `library-search` (matches title, line and app name; clear button), **New step** (`library-new-step`), and all steps sorted by title (`library-step-<id>`), each with "in no list" / "in 1 list" / "in N lists". A tap opens the step editor; swipe left shows **Remove** (no full swipe), which asks "Remove “<title>”?" — "It is not used in any list." or "It is used in N lists. It leaves the library and these lists." A step can be dragged out of the library (iPad). With a picker, each row has a plus (`library-add-<id>`) or a tick when it is already in the list. Empty: "No steps yet. Make the first one." / "No step matches."

**Step editor** (sheet; title "New step" or "Edit step"; Cancel `step-cancel`, Save `step-save`):
1. **App**: a grid of "No app, just a tick" (`step-app-none`), every app of the catalog (`step-app-<key>`) and "Another app" (`step-app-other`). Picking an app fills the first page of the app as the address, the app's default tile, and the title (when the title is empty or still the previous app's name).
2. **Page to open in <app>**: the pages of the app with their addresses and a tick; an app with no page says "<app> has no pages to pick. It just opens."
3. For "Another app": a name field and an address field (`myapp://page`).
4. **On the card**: Title (`step-title`) and "What to do there" (`step-line`).
5. **Must step** switch (`step-must`); "Must steps stay in the Short version."
6. **About N min** stepper (`step-minutes`), 1 to 30.
7. **Tile** (its figures show in the step rows and let the step tick itself): "None" (`step-tile-none`) or one of the 15 tiles (`step-tile-<key>`).
- Save: an empty title becomes the app name, or the other app's name, or "Step". A step opened from the library, changed, and used in **more than one** list asks "Used in N lists": "Change it everywhere" or "Save as a new step" (the old step stays in the library; the button reads "Save as a new step for this list" when the editor was opened from a list, "... in the library" otherwise; from a list the new step replaces the old only in that list, and that change is saved at once). A step that was removed on another device while the editor was open asks "This step was removed on another device." with "Save it as a new step" and Cancel. Changing the app drops a custom symbol and colour (another app gets its own).
- A new step: no app, must, 2 minutes.

### 6.4 History (`history-screen`)

- Month card: previous month word button (`history-prev`, "‹ November"), the month title (`history-month-title`, "December 2026", in English), the next month button (`history-next`, "January ›") shown only when the shown month is before the current one. The grid has the seven weekday letters (Mon first), blanks for the first week, and one cell per day: the day number (bold today, with a thin outline) and two marks — left the morning, right the evening (4.6). Key below: "all ticked", "some", "skipped" and "left = morning · right = evening". With no history: "Your mornings and evenings will show here."
- A day that has a walk-through is a button (`history-day-<yyyy-MM-dd>`); a day without is plain. Spoken: "<n>, morning <word>, evening <word>" (nothing, all ticked, some ticked, skipped).
- **Day sheet** (`history-day-sheet`, title "Tuesday 8 December", **Done** `history-day-done`): a card for each of the morning and the evening that exist — list name, "Morning · started 07:00", and every step with its app badge, title and its state: green tick; "ticked by itself" and a tick; "skipped" and a grey arrow ring; "not reached" and an empty ring. Both cards use the History colour (raspberry).
- **Skipped most · last 30 days** card (`history-skipped-card`): up to 5 steps with badge, title and "N times" / "1 time"; empty: "Nothing skipped in the last 30 days."

### 6.5 Settings (0.4: the fifth tab, see 17.2; before, a sheet from the gear; **Done** `settings-done`)

Five cards (at most 640 wide):
1. **Reminders**: switch "Remind me at each walk-through's time" (`settings-reminders`); a red note if iOS notifications are off; "This iPhone only. The times are set per place in Plan." Switching on asks for the notification permission (alert, sound).
2. **Tiles from this iPhone**: Calendar — "Allow" (`settings-allow-calendar`) or "Allowed"; Sleep from Apple Health — "Allow" (`settings-allow-health`) or "Asked" (an allowed or asked row shows an open lock), with the note "Apple does not tell apps whether you said yes; if the Sleep tile stays empty, allow it in the Health app."; Weather — "Allow" (`settings-allow-weather`) or "Allowed", with "The weather comes from Open-Meteo. Only your rough place, within about 10 km, is sent."
3. **Tiles from other apps**: "Tiles of your other apps show Open until those apps share their figures."
4. **Your data**: a cloud line (the storage notice if any; else "On this iPhone only — iCloud is off", or "Kept in iCloud" / "Kept in iCloud · last checked HH:MM"); **Safety copies** (`settings-copies`, "N kept") opening the copies page; **Make a copy now** — "Copy made." or "The copy could not be made."
5. **About**: How it works (`settings-guide`), What's new (`settings-whatsnew`), and the version line "Version 0.1 (1)" (`settings-version`).

**Safety copies page**: "No copies yet. Use "Make a copy now" in Settings." when empty; otherwise newest first, each row with date and time ("8 Dec 2026 · 20:31"), a summary ("N steps · N lists · N walk-throughs", or "Cannot be read") and **Restore**. Restore asks "Restore this copy?" — "Restore the copy of <date>? Everything changed since then is replaced on all devices." with "Restore" and "Cancel". A failed restore says "That copy could not be restored."

### 6.6 How it works (`guide-screen`)

A page of cards, one for each part, with the sentence "The app in a minute. Each part has a picture of the real screen and a few short lines.", then (0.3) an amber row "Course: learn it with a practice screen" (cap badge, `arrow.up.right` at the end, id `guide-course`) that opens Walk Through's own course, https://claude.ai/artifact/Uxt3wZUcDgyFgD4Dov9Aoq, in the browser. Each card: a 36 pt badge, the heading in the part's colour, the picture (day or night file; a tap, `guide-picture-<part>`, shows it bigger in a sheet with its numbered circles and lines and a Done button), "Tap the picture to see it bigger.", then 2 to 5 one-sentence lines (a line with a number starts with the same numbered circle as on the picture). A part with no picture file shows no picture and no gap. In 0.1 the 7 pictures exist as `App/Resources/Guide/guide-<part>-day.png` and `-night.png` (real screens with invented data, all 1206 x 2622 pixels, day and night alike) and show with numbered circles. A line with a number matches the circle with that number; lines about something not on the picture have no number. The card id is `guide-part-<part>`.

Parts, in order (id, title, colour; picture name): `run` A walk-through (violet; guide-run); `today` Today (violet; guide-today); `board` The Board (amber; guide-board); `week` The week grid (indigo; guide-week); `list` A list (blue `2F6FB7`; guide-list); `step` A step (coral `E8604C`; guide-step); `reminders` Reminders (`C0392B`; no picture); `history` History (raspberry; guide-history); `figures` Where the figures come from (`2F8F6B`; no picture); `signs` Signs in this app (`7A5AA6`; the sign list of 5.2, ids `sign-<sign id>`); `words` Words in this app (`4F5BD5`; the five word lines). A test checks that every part has 1 to 5 lines and that the signs part has at least 6 signs.

(0.4: the part `week` is now titled "Plan" and describes the new Plan; a new part `garmin` "Garmin sleep tip" (`2F8F6B`, no picture) stands between `step` and `reminders`; see 17.8 and 17.9. Circle positions and picture names are unchanged.)

### 6.7 What's new (`whatsnew-screen`)

One card for each version, newest first (`whatsnew-<version>`): sparkle badge, "Version 0.1", the date ("8 Dec 2026"), and groups "New" (green), "Changed" (amber), "Fixed" (red); a group with no lines is not shown. Version 0.1 has 27 "New" lines and nothing else.

## 7. Example data ("Start with examples" and the demo)

### 7.1 The examples (a first start only, owner's choice)

17 steps (title — line — app — must? — minutes — tile):

| Id | Title | Line | App | Must | Min | Tile |
|---|---|---|---|---|---|---|
| habits | Tracking | Tick today's habits | tracking | yes | 2 | habits |
| tasks | PARAGON | Pick tomorrow's three tasks | paragon | yes | 3 | tasks |
| cal | Calendar | Look at tomorrow | calendar | yes | 1 | calendar |
| budget | Budget | Check the pay month | steward | no | 2 | budget (own symbol `chart.pie.fill`, colour `3F7FE0`) |
| wealth | Wealth | Look at the total | steward | no | 1 | wealth |
| diary | Diary in PARAGON | Three lines about today | paragon (`amspara://capture`) | yes | 3 | none (own symbol `pencil.line`, colour `B0466A`) |
| clothes | Clothes | Lay out tomorrow's clothes | none, no link | no | 1 | none (`tshirt.fill`, `6B5B95`) |
| night | Magic Morning | Choose the routine · Good night | morning | yes | 1 | sleep (`moon.stars.fill`, `4B3F8F`) |
| weather | Weather | What to wear today | weather | no | 1 | weather |
| caltoday | Calendar | Look at today | calendar | yes | 1 | calendar |
| training | Triathlon Training | See today's session | triathlon | yes | 1 | training |
| inbox | PARAGON inbox | Empty the inbox | paragon (inbox page) | no | 4 | none (`tray.full.fill`) |
| subs | Subscriptions | Anything renewing this week? | subscriptions | no | 1 | subscriptions |
| seed | Seedboard | Sort the waiting seeds | seedboard | no | 3 | seedboard |
| parcels | Order Journey | Parcels on the way | orderjourney | no | 1 | packtrack |
| health | Health Mgt | Anything due this week? | health | no | 2 | health |
| reading | Reading | Note today's pages | reading | no | 1 | reading |

5 lists: "Workday evening" (evening: habits, tasks, cal, budget, diary, night; 6 steps, 12 min, Short version 5 steps 10 min); "Friday evening" (habits, budget, wealth, subs, tasks, cal, night); "Sunday review" (habits, inbox, seed, parcels, health, reading, cal, night); "Workday morning" (weather, caltoday, training, tasks); "Weekend morning" (weather, caltoday, reading).

Week: Monday to Friday morning = Workday morning; Monday to Thursday evening = Workday evening; Friday evening = Friday evening; Saturday and Sunday morning = Weekend morning; Sunday evening = Sunday review; Saturday evening has none. Reminder times: Saturday and Sunday morning 08:30, Sunday evening 19:00, Friday evening 21:00; every other place uses the default (07:00 / 20:30). All 15 tiles on the Board in catalog order. Start with examples merges these into the data (so ids are fixed: `step_<id>`, `list_<id>`).

### 7.2 The sample (pictures, demo and screen tests only)

The examples plus 35 days of invented history before the shown day (both parts of each day that has a list; a missed morning every ninth day back; letting-go evenings, skipped steps and self-ticked first steps follow fixed patterns), and with `-running` this place's walk-through under way with its first step ticked by itself. Every tile has invented figures (`TileReading.sample`).

## 8. Tiles

15 tiles. "Source" says where the figures come from in 0.1.

| Key | Name | App | Colour | Symbol | Source in 0.1 |
|---|---|---|---|---|---|
| wealth | Wealth | Financial Steward | `2E9E5B` | `chart.line.uptrend.xyaxis` | other AMS app: no figures yet, shows Open |
| budget | Budget | Financial Steward | `3F7FE0` | `chart.pie.fill` | other AMS app: no figures yet |
| calendar | Calendar | Calendar | `E0453A` | `calendar` | this iPhone (calendar events, with permission) |
| tasks | Tasks | PARAGON | `E8604C` | `list.bullet.rectangle.fill` | other AMS app: no figures yet |
| habits | Habits | Tracking | `7A5AF8` | `checkmark.circle.fill` | other AMS app: no figures yet |
| sleep | Sleep | Magic Morning | `4B3F8F` | `bed.double.fill` | this iPhone (Apple Health sleep, with permission) |
| training | Training | Triathlon Training | `F0792A` | `figure.run` | other AMS app: no figures yet |
| weather | Weather | Weather | `4A9BE8` | `cloud.sun.fill` | this iPhone (location and Open-Meteo, with permission) |
| packtrack | Order Journey | Order Journey | `CC5A71` | `box.truck.fill` | other app (the key keeps its old name) |
| countdown | CountDown | CountDown | `C2378A` | `hourglass` | web app: opens only |
| subscriptions | Subscriptions | Subscriptions | `8E4FD0` | `arrow.triangle.2.circlepath` | other AMS app: no figures yet |
| health | Health Mgt | Health Mgt | `D9506E` | `heart.text.square.fill` | other AMS app: no figures yet |
| reading | Reading | Reading | `7A8F2A` | `book.fill` | other AMS app: no figures yet |
| ferment | Ferment Log | Ferment Log | `C9A227` | `waterbottle.fill` | other AMS app: no figures yet; the app has no link, so the tile cannot open it |
| seedboard | Seedboard | Seedboard | `5FA83A` | `leaf.fill` | other AMS app: no figures yet |

A tile's small picture is one of: none; a bar (0 to 1); a row of up to 10 dots (the dots shrink, down to 3 pt, so the row always fits its frame); a small line of values; a day strip from 06:00 to 22:00 with blocks. A tile with no figures shows its name, the app's symbol large and "Open". A step whose tile has no figures never ticks by itself.

## 9. App catalog

22 apps in 0.1; 25 since 0.4.1 (Fantastical and Garmin Connect in 17, Instructions in 18). A step picks one app; the first link is "the usual one" (used when a step is made, and by a Board tile). Colours are hex without #; the night look is made from the day colour on screen.

| Key | Name | Colour | Symbol | Default tile | Links (name: address) |
|---|---|---|---|---|---|
| paragon | PARAGON | `E8604C` | `list.bullet.rectangle.fill` | tasks | Today list: `amspara:///list/today`; Inbox: `amspara:///list/inbox`; Capture a thought: `amspara://capture` |
| tracking | Tracking | `7A5AF8` | `checkmark.circle.fill` | habits | Today: `amstracking://today`; Yesterday: `amstracking://yesterday` |
| morning | Magic Morning | `E58A2E` | `sunrise.fill` | sleep | Open: `amsmorning://open` |
| steward | Financial Steward | `2E9E5B` | `banknote.fill` | budget | Open: `amsfinancialsteward://`; To decide: `amsfinancialsteward://open/to-decide`; Cash: `amsfinancialsteward://cash` |
| calendar | Calendar | `E0453A` | `calendar` | calendar | Apple Calendar: `calshow://` (Fantastical is its own app since 0.4) |
| triathlon | Triathlon Training | `F0792A` | `figure.run` | training | Today: `amsworkoutsync://today`; Plan: `amsworkoutsync://plan`; Body: `amsworkoutsync://body` |
| weather | Weather | `4A9BE8` | `cloud.sun.fill` | weather | Apple Weather: `weather://` |
| health | Health Mgt | `D9506E` | `heart.text.square.fill` | health | Open: `amshealth://` |
| subscriptions | Subscriptions | `8E4FD0` | `arrow.triangle.2.circlepath` | subscriptions | Inbox: `amssubscriptions://inbox` |
| reading | Reading | `7A8F2A` | `book.fill` | reading | Open: `amsreading://` |
| ferment | Ferment Log | `C9A227` | `waterbottle.fill` | ferment | none (no link yet) |
| seedboard | Seedboard | `5FA83A` | `leaf.fill` | seedboard | Open: `seedboard://` |
| countdown | CountDown | `C2378A` | `hourglass` | countdown | Open: `amscountdown://` |
| big12s | Big 12S | `3B3FA8` | `book.closed.fill` | none | Today: `big12s://today` |
| workout | Workout Companion | `B5451B` | `dumbbell.fill` | none | Open: `amsworkouts://` |
| shopping | Shopping Companion | `D4691E` | `cart.fill` | none | Open: `amsshopping://` |
| packing | Packing | `5466C9` | `suitcase.fill` | none | Open: `amspacking://` |
| watchlater | WatchLater | `C0392B` | `play.rectangle.fill` | none | Open: `amswatchlater://` |
| breathcold | Breath & Cold | `2F6FB7` | `lungs.fill` | none | Cold Shower: `amsbreathcold://cold`; Breathing: `amsbreathcold://breathe`; Apnea: `amsbreathcold://apnea` |
| divelog | Dive Log | `1F4E9E` | `water.waves` | none | Open: `amsdivelog://` |
| applehealth | Apple Health | `E0356B` | `heart.fill` | none | Open: `x-apple-health://` |

A step with no app or "Another app" uses symbol `checkmark.seal.fill` and colour `6B5B95` (or `arrow.up.forward.app.fill` for Another app). A test checks that no catalog app is teal (`008080`), every app key is unique, and every app and tile named by a sample step exists.

Not every opened address is guaranteed to exist in the other app (the owner's own apps answer to the schemes above; Apple apps use `calshow://`, `weather://`, `x-apple-health://`). The Info.plist does not list the schemes in `LSApplicationQueries` because the app never asks whether an app can open an address; it just opens it.

## 10. Links other apps can call

Scheme `amswalk` (registered in the Info.plist, role Viewer). Only the part after `amswalk://` matters (written without a third slash).

| Link | What it does | Tab shown |
|---|---|---|
| `amswalk://done` | Ticks the step that is waiting for a return, if the waiting belongs to this place's walk-through and the step is still open. No minimum time and no check that the app was left. The memory is cleared. | Today |
| `amswalk://start` | Starts this place's planned list (full version) when no walk-through of this place exists and a list is planned. Otherwise nothing. | Today |
| `amswalk://board` | Opens the Board. | Board |
| anything else with the scheme | Nothing is done. | Today |

`amswalk://start` is ready for the "after Magic Morning" start; the matching addition in Magic Morning is not made yet (section 13).

## 11. Launch arguments (tests and pictures)

| Argument | Effect |
|---|---|
| `-demo` | Invented sample data (7.2) in a fresh temporary folder, never iCloud; tile figures invented; own settings store; reminders never planned. |
| `-empty` | With `-demo`: no data at all (the very first start: the welcome page). |
| `-running` | With `-demo`: this place's walk-through is under way, first step ticked. |
| `-uiTesting` | Empty data in a fresh temporary folder, never iCloud; tile figures invented. |
| `-demoTime yyyy-MM-ddTHH:mm` | Fixes the moment the screens use (the screen tests use `2026-12-08T20:31`, a Tuesday evening). Not used by the file, the daily copy, the return rule or the reminders. |
| `-look light` / `-look dark` | Forces the look (simulators turn dark by themselves). |
| `-tab board|plan|history` | Opens on that tab (default today). |
| `-settings` | Opens Settings at once. |
| `-needsUpdate`, `-saveProblem`, `-waitingForCloud` | In a test run only: pretend the file is from a newer version; pretend a save failed ("The file could not be written."); pretend iCloud has not delivered the file. |

In `-demo` and `-uiTesting`, the "habits" sample tile says nothing is open, so the first step of the example lists ticks itself at once (the screen test relies on this).

## 12. Permissions and when each is asked

Nothing is asked on its own. Each permission is asked only when the owner presses its row.

| Permission | When | Used for | Words in the system question |
|---|---|---|---|
| Notifications (alert, sound) | When the "Remind me" switch in Settings is turned on | Reminders | system words |
| Calendar, full access | "Allow" on the Calendar row in Settings | Reading today's or tomorrow's events for the Calendar tile; nothing is changed | "Walk Through reads your calendar to show today's and tomorrow's events on the Calendar tile. Nothing is changed." |
| Apple Health, read sleep | "Allow" on the Sleep row | Last night's sleep for the Sleep tile; nothing is written | "Walk Through reads last night's sleep from Apple Health to show it on the Sleep tile. Nothing is written back." (and "Walk Through writes nothing to Apple Health.") |
| Location, when in use (reduced accuracy) | "Allow" on the Weather row (the question appears once; later presses ask for the location again) | A rough place for the weather | "Walk Through uses your rough place to show the weather for where you are." |
| iCloud (container) | Not a question: through the app's iCloud setting | The shared file | none |

The weather is fetched from `api.open-meteo.com` (no account); the request holds only the rough place, rounded to one decimal (about 10 km), and asks for the next 2 days. The place is kept on the device. Entitlements: iCloud Documents (container above), HealthKit with no sharing. No tracking, no ads.

## 13. What 0.1 does not do yet

(Still true in 0.2 unless section 16 says otherwise.)

- **Figures from other AMS apps.** Wealth, Budget, Tasks, Habits, Training, Subscriptions, Health Mgt, Reading, Ferment Log and Seedboard show their name and "Open" until those apps share figures. Only Calendar, Sleep and Weather show figures (from the iPhone).
- **Order Journey and CountDown** open, but do not share figures yet.
- **Tracking and Ferment Log have no link yet** (the owner's words): their steps cannot open the app. In the code Ferment Log has no address at all (a step for it becomes a plain "Done" step and its tile says it cannot be opened). Tracking has the addresses `amstracking://today` and `amstracking://yesterday` in the catalog, but the Tracking app does not answer them yet, so opening it does not work (see Found while writing, 15).
- **"After Magic Morning" start.** Walk Through's side is ready (`amswalk://start`); Magic Morning needs a small addition to call it. Until then the walk-through is started with the Start button or a reminder.
- **No Home Screen widget and no Lock Screen card.** The owner did not pick them.
- No automatic way to know what happened in another app: a step is ticked when the owner comes back after really leaving the app, 3 seconds to 3 hours.

## 14. Building, testing, releasing

- Needs Xcode 26, `xcodegen`. The `.xcodeproj` is generated and not in git.
- **Build the project**: `xcodegen generate`, then open `AMSWalkThrough.xcodeproj` (scheme `AMSWalkThrough`; targets: the app and `AMSWalkThroughUITests`).
- **Rule tests** (WalkCore, seconds, anywhere): `swift test --package-path Core`. Tests: `RulesTests` (slot keys, which place is now, run ticks / skips / takes back, Short version, ticking by itself, the 3-second rule, month marks, skipped most, reminders, the tile makers, sample and catalog), `StoreSafetyTests` (missing keys, damaged entries kept, newest wins in both orders, equal-time ties, removals, week plan, restore re-stamps, millisecond round trip, newer format, bytes proved, days), `GuideTests` (parts and signs, newest change is 0.1).
- **Screen tests**: `WalkUITests` — one per screen, found by identifier: welcome with examples, walk-through ticks / skips / finishes, Board and chooser, Plan place sheet and list, History month, Settings and guide. `testPictures` writes the pictures for How it works and for checking by eye, only when the environment variable `SHOTS` (given to xcodebuild as `TEST_RUNNER_SHOTS`) names a folder. They run with `-demo -demoTime 2026-12-08T20:31`.
- **GitHub**: `.github/workflows/tests.yml` runs the rule tests on every push and pull request (macOS 15).
- **Release to TestFlight**: `Tools/release.sh <build number>`. It needs three values in the environment, kept outside the repository: `ASC_KEY_PATH` (the App Store Connect key file), `ASC_KEY_ID` and `ASC_PY` (the private helper script). It runs `xcodegen`, archives from nothing for iPhone and iPad (`generic/platform=iOS`), uploads, and fails when Apple's upload does not say it succeeded. `Tools/what_to_test.py <build> <file>` then writes the "What to Test" note (the file is `Docs/what-to-test/<version>.txt`); it needs `ASC_PY` and the app's App Store Connect id, which is still `TODO` in the script.
- iPad needs all four orientations (upload error 90474). The app's identity in App Store Connect is `com.schabbauer.AMSWalkThrough` and is never changed. Team `D24ENP83QQ`.
- Every new version updates What's new, How it works (every changed part and its picture), and this specification. One new rule = one small data test; one new screen = one screen test.

## 15. Found while writing

Marked sure (the code plainly does it), likely (very probably a bug or gap), possible (worth a look). None of these was changed. Points found earlier that the code has since fixed are not repeated here.

1. (Done in 0.1: How it works has its 7 pictures, day and night, with numbered circles.)
2. **possible** — The "No mark" sign is `square.dashed` (`Guide.swift`, sign `blank`), but the month view draws nothing for a blank place (`HistoryScreen.swift`, `MarkView`). The sign "ticked by itself" (`checkmark.circle`) is never drawn; the screens use the same filled tick plus the words "ticked by itself" (`TodayScreen.swift` `StepRow`, `HistoryScreen.swift`).
3. **likely** — Marks still missing from "Signs in this app": the progress capsules of Today are covered by the "row of short bars" sign, but the eye / crossed-out eye of the tile chooser, the open lock in Settings, the outline around the step that is up now, the tick-badge on a step's icon and the "Not saved" strip are not listed (`BoardScreen.swift`, `SettingsScreen.swift`, `TodayScreen.swift`). The owner's sign rule says every mark that means something is listed.
4. **possible** — Colour used for two things: green `2E9E5B` is both "done / full" (`Theme.swift`) and the colour of Financial Steward and the Wealth tile (`Catalog.swift`); amber `D9821F` is both the Board and the "one colour for each app" sign. (Solved in 0.2: the Budget tile is now its app's green, every tile has its app's colour. New in 0.2: the Sleep tile is amber `E58A2E`, close to the Board amber.)
5. **likely** — "Skipped most" counts the open steps of a walk-through that is still running past midnight (its day is before today), although the comment says "a finished day" (`Core/Sources/WalkCore/Rules.swift`, `History.mostSkipped`). The label says "last 30 days" but the check covers 31 calendar days including today.
6. **possible** — A reminder time between 00:00 and 02:59 on an evening place can no longer be set (the picker stops at 23:59), but a time stored by an older file outside the limits is only moved when the place sheet is opened; until then it fires at that time on the calendar day (`Rules.swift`, `Reminders.plan`).
7. **possible** — "New list for this place only" saves the list at once (`WeekGridView.swift`, `makeOwnList`), so Cancel in the editor that opens afterwards does not undo it. ("New list" in Plan is a draft until Save and is not affected.)
8. **possible** — Drag to reorder with `onMove` in a plain list may need the edit mode on iPhone; the screens promise "touch and hold" (`ListEditor.swift`, `BoardScreen.swift`). The screen tests do not cover reordering.
9. **possible** — (0.2: unchanged) `amswalk://done` ticks the remembered step of this place's walk-through without checking that 3 seconds have passed or that the app was left (`Walk.swift`, `handle`).
10. **possible** — Switching reminders off removes all pending notifications of the app, not only those starting with `walk.` (`Walk.swift`, `ReminderCenter.switchOff`).
11. **possible** — The step editor limits minutes to 1...30 and silently lowers a stored larger number when the step is opened and saved (`StepEditor.swift`).
12. **possible** — `Store.syncNow` is never called (`Store.swift`).
13. **sure** — `Tools/what_to_test.py` still has `APP_ID = "TODO"`, so the script stops until it is set.
14. **possible** — The UI test `testSettingsGuideAndVersion` does not check the version line (`UITests/WalkUITests.swift`).
15. **possible** — The brief says Tracking has no link yet, but `Core/Sources/WalkCore/Catalog.swift` gives it two addresses (and the example steps use them, `Sample.swift`), so the app offers a page it cannot open.

16. **possible** — (0.2) The Skip reason strip and the Note button sit only until the next step is acted on; a reason or note cannot be added later from History.
17. **possible** — (0.2) A paused walk-through is only kept on offer while it belongs to the place right before the clock's place; a pause longer than that place's end plus 12 hours is not shown on Today (it stays in History).
18. **possible** — (0.2) "Add a step for today" reopens a finished walk-through and clears its end time, so its minutes in History count to the new end.
19. **possible** — (0.2) The glance files are the contract for the other apps, but no app writes them yet, and a file without `updated` is never stale.
20. **possible** — (0.2) Tiles of phone figures (Calendar, Sleep, Weather) ignore a glance file with their key.
21. **possible** — (0.2) Reminders are still removed all together when reminders are switched off (item 10), now including "Later" ones.

### Known limits

- The week plan (which list sits where, the times) is replaced as a whole between devices: when iPhone and iPad both change it before syncing, the later change wins.

## 16. 0.2 additions (build 2, 8 Dec 2026)

Everything here is in the code. Things that already existed in 0.1 and only got better are marked "better".

### 16.1 Pause, reminders, nudge, Later
- **Pause** (`RunRecord.paused`): a walk-through under way can be paused. Today shows "Paused at step N of M" and **Carry on**. Any tick, skip or "Not done" clears the pause.
- A paused walk-through stays on offer for **12 hours** after it was paused (`WeekClock.pausedFor`), also when the clock has moved to the next place. An unpaused one keeps the old 1 hour (4.2). Only the place right before the clock's place can be kept.
- **Tapping a reminder** starts step 1 of that place's planned list (full version). If a walk-through exists it opens it; a paused one carries on. `amswalk://start` now does the same (better: it also carries on a paused walk-through).
- **Second nudge**: 20 minutes after the first reminder (`Reminders.nudgeAfter`), titled "Still time for your morning/evening walk-through", planned only while the walk-through has not been started. Switch "Second nudge after 20 min" in Settings, on to begin with, per device (`reminders.nudge`).
- **Later**: press and hold a reminder: "Later: 10 min", "Later: 30 min", "Later: 60 min". The same reminder comes again after that time. Such a reminder stays when the plan is renewed, until the walk-through of that day and part has started.
- Sounds: `walk-morning.caf` for morning places, `walk-evening.caf` for evening places. A reminder shown while the app is open appears as a banner with sound.
- Reminders are not planned for days away (16.2), use Sunday's place on holidays (16.3) and count only the steps due that day (16.4). They still exist only for places that have a list and are not quiet (better).

### 16.2 Days away
- `WeekPlan.away`: list of spans `{from, to}` as day texts, **both ends included**. A span is stored with the earlier day as `from`.
- On a day away: no planned list (`WeekClock.plannedList` is nil), no reminders, Today shows "Away until <day>" with "Change in Plan", and History marks nothing for that day (blank, not skipped).
- Plan: "Days away" card with Add (first and last day, Cancel/Save) and Remove (asks first). Only spans that have not ended are listed.

### 16.3 Holidays
- `WeekPlan.holidaysAsSunday`, on to begin with. When on, a day that is a Swedish holiday walks **Sunday's** places (list and time).
- The holidays (`SwedishHolidays`): New Year's Day, Epiphany (6 Jan), Good Friday, Easter Sunday, Easter Monday, May Day, Ascension Day, Whit Sunday, National Day (6 Jun), Midsummer Eve (the Friday 19 to 25 Jun), Midsummer Day (the Saturday 20 to 26 Jun), All Saints' Day (the Saturday 31 Oct to 6 Nov), Christmas Eve, Christmas Day, Boxing Day, New Year's Eve. Easter by the standard Gregorian rule.
- Today shows "<name>: Sunday's list" (only when the switch is on). Plan shows the next holiday.

### 16.4 Repeating steps
- `Step.repeats`: **every time** (default), **every other week** A or B (weeks counted from Monday 1 Jan 2001, so it alternates also across a year with ISO week 53; the editor offers "this week on" / "next week on"), **first of its weekday in a month** (the day of the month is 1 to 7).
- A step not due is left out when a walk-through starts, in its minutes (Today card, Short version, reminder text) and in the reminder's step count. Existing walk-throughs keep the steps they started with.
- Step editor: "How often" picker. Plan rows show the short words ("every other week", "1st in month") after the minutes.

### 16.5 The walk-through card
- **Skip reasons** (`StepResult.reason`): after Skip a strip "Why?" offers **no time**, **not needed**, **later** (one tap, optional). The reason is cleared if the step stops being skipped. Shown in History as "skipped · no time".
- **Note** (`StepResult.note`): after Done the green strip has "Note"; it asks "What I did" and keeps a few words. Shown in History and in the card list. Empty text clears it.
- **Extra steps** (`StepResult.extra`): "Add a step for today" lists library steps not yet in the walk-through. The step goes right after the current open one, for that day only, and a finished walk-through opens again. History adds "· today only".
- The card header reads "About X min left" (0.6.4; "Step N of M · " before) (open steps' minutes) instead of the list name. The finished card shows the minutes from start to end and the button "Write in your diary" (opens `amspara://capture`; says so when PARAGON does not open).
- Skip and Done are wide buttons low on the card. **Keys**: Return = Open (when the step has a page), Space = Done (a step with no page: Space is its one main button), S = Skip.
- A soft tap in the hand (success feedback) when steps tick themselves or on return.
- "Try it" in the list editor: the cards of the list, Back / Next (Space = Next), nothing saved, no app opened.
- **Pause** button next to "Start over" (see 16.1).

### 16.6 Board
- Two Boards: `BoardPlan.tiles` (morning) and `BoardPlan.evening`. The picker at the top starts with the part of the place shown on Today. **The evening Board falls back to the morning tiles until it is changed** (`evening` is nil); the first change on the evening Board saves its own list. The tile list is called "Morning tiles" or "Evening tiles".
- **Sizes** (`BoardPlan.sizes`, tile key to small / wide / large, the same for both Boards, small when missing): small = 1/3 of the row, wide = 2/3, large = the full row and **170 pt** tall (others 112 pt). **iPhone 3 columns, iPad 6**; a tile that does not fit starts a new row. Wide and large tiles with a 7-day line show it with the words "7 days".
- 7-day lines (`TileReading.week`, 7 values, oldest first): Calendar = number of events on each of the next 7 days from the tile's day; Sleep = hours slept in the last 7 nights; Weather = highest temperature of 7 days (the forecast request now asks for 8 days, was 2); a glance file's `week` (16.7).
- "Today at a glance" (evening: "Tomorrow at a glance"): one wide card with the first calendar line, the weather and last night's sleep, shown when at least one has figures.
- Tap a tile: opens the page of the first step that uses this tile and has a page; otherwise the app's first address (better).
- Colour: every tile uses its app's colour (`TileCatalog.hex`). Budget is now Steward green, Sleep amber.
- Settings "Example figures": tiles with no figures show invented ones, marked "Demo". Off to begin with. Not used in the demo mode.

### 16.7 Figures from other apps (glance files)
- Contract: each AMS app writes `Documents/Glance/<tile>.json` in Walk Through's iCloud container (`iCloud.com.schabbauer.AMSWalkThrough`). Walk Through reads the folder on every refresh and starts the download of files still in the cloud.
- Fields: `tile` (key from section 8) and `figure` (needed); `line`, `bar` (0 to 1), `dots` ([total, filled]), `week` (list of numbers), `doneToday`, `nothingOpen`, `updated` (ISO 8601). Missing or wrong fields are ignored except `tile` and `figure`.
- Picture order: `bar`, else `dots`, else `week` (when more than one value).
- **Stale after 36 hours** (`GlanceFile.freshFor`) by `updated`; a file without `updated` is never stale. A stale, empty or unknown-tile file is ignored.
- **`doneToday` or `nothingOpen` true: a step with that tile ticks itself** (shown "ticked by itself", rule 4.3).
- Only tiles whose source is an app are read from files; Calendar, Sleep and Weather keep their phone figures.
- No AMS app writes these files yet (section 13).

### 16.8 Plan
- Tap a day's name in the week grid: "Copy <day>": its morning and evening (list, time, reminder on or off) go to the ticked days. Quick: Mon–Fri, Sat–Sun, All. Cancel / "Copy to N". Renews the reminders.
- "Ready-made": Workday morning, Workday evening, Weekend morning, Weekend evening, Travel day. Steps already in the library (same app, page, title and words) are used; the others are added from the examples. The new list opens at once.
- Touch and hold a list: Duplicate (better; the button in the list stays). The copy is called "<name> copy".
- iPad: a step dragged from the library can be dropped anywhere on the list (better).
- Days away and the holiday switch: 16.2 and 16.3.

### 16.9 Data format 2
- `WalkData.currentFormat` = 2. New fields, all with defaults, so a format 1 file reads and nothing is lost: `Step.repeats`; `WeekPlan.away`, `WeekPlan.holidaysAsSunday`; `BoardPlan.evening`, `BoardPlan.sizes`; `StepResult.note`, `.reason`, `.extra`; `RunRecord.paused`.
- An unknown value of `repeats` reads as "every time".
- The glance files are separate files and not part of `walk.json`.

### 16.10 History
- **Month / Year** switch. Year: 12 small months, one square per day; green = all marked parts full, grey = all skipped, amber = anything else, faint = nothing. Tap a month to open it. Previous / next year buttons; no year after the current one.
- **Minutes per week** (`History.minutesPerWeek`): the last 6 weeks (Monday first), the average of start-to-end minutes of **finished** walk-throughs; one over **3 hours** is left out; a week with none shows a dash.
- **Save History as a file**: a `.csv` ("Walk Through history.csv") with the columns **Day, Part, List, Step, App, State, Reason, Note**; one row per step, newest day first; State is done, ticked by itself, skipped or not reached; text with commas, quotes or line breaks is quoted.
- **Skipped most** hint: a step skipped 3 times or more shows "Often skipped: make it optional?" and **Make optional** (asks first; the step stays in its lists, the Short version leaves it out). When already optional it says to take it out in Plan.
- Notes, reasons and "today only" show in the day's list.

### 16.11 Test all links (Settings, Tiles from other apps)
- One row for each app in the catalog with its first address. On opening, the screen asks the system "can this open?" (`canOpenURL`) for each address. A green tick "Opens" means the app answered; a grey cross "Not here" means it did not, or the app has no address.
- The system only answers for addresses listed in `LSApplicationQueriesSchemes` (Info.plist, from `project.yml`): amspara, amstracking, amsmorning, amsfinancialsteward, calshow, x-fantastical, amsworkoutsync, weather, amshealth, amssubscriptions, amsreading, seedboard, big12s, amsworkouts, amsshopping, amspacking, amswatchlater, amsapnea, amsdivelog, x-apple-health. A new address needs a new entry there.
- "Open" on a row tries the page for real and updates that row.

### 16.12 Looking for the file in iCloud (fix)
- 0.1: a device holding nothing stayed on "Looking for your walk-throughs in iCloud" until the owner pressed "Start without waiting".
- 0.2: such a device goes on by itself **once iCloud has listed the folder, or after 10 seconds**. While looking, it looks again after 11 seconds. A device that holds records still waits for the list or 45 seconds. Safe because a device holding nothing never writes (3.6), later saves merge with the shared file when it turns up, and the watcher keeps looking.

### 16.13 Not built here (needs the other apps)
- "Back to Walk Through" buttons in PARAGON, Tracking, Magic Morning and Triathlon; Tracking's Today and Yesterday link; Magic Morning's Start button (calls `amswalk://start`); and real figures from Financial Steward, PARAGON and Triathlon (glance files, 16.7). Walk Through is ready; those apps change in their own versions.

### 16.14 Version
- `project.yml`: MARKETING_VERSION 0.2, CURRENT_PROJECT_VERSION 2. New tests: `HolidayTests`.

## 17. 0.4 additions (build 4, 8 Dec 2026)

Changes from the owner's field test of 0.2 (design "B"). 0.3 added only the Board tile menu (6.2). Everything here wins over earlier sections.

### 17.1 Morning yellow, evening lilac
- Morning is yellow and evening is lilac in every place that shows a part: Today's big card and title, the step card, the Plan chips and list cards, and the Board's Morning / Evening switch. Before, both used the violet of Today or the indigo of Plan. The colours are part of the signs "Sunrise, yellow" (`morning`) and "Moon with stars, lilac" (`evening`) in How it works. Morning yellow is `E0A800` (strong) / `FFDC5C` (card); evening lilac `8E6FE0` / `D9CBFA`; deep versions at night (Theme.fill/onFill). So that yellow means only morning, the month view's half circle ("some ticked") is now orange `E07A2E` and the History hint bulb raspberry.

### 17.2 Five tabs, Settings a tab
- Tabs in order: Today, Board, Plan, History, **Settings**. Settings is the fifth tab; it is no longer a sheet. The gear (`settings-button`) on Today and on the Board is removed. The contents of Settings (6.5) are unchanged apart from the new place; its **Done** button is not needed as a tab.

### 17.3 Plan, redesign
- **Week** (top): 7 rows, Monday to Sunday. Each row has a morning chip (yellow: list name and time) and an evening chip (lilac). An empty place shows a dashed "+ Add". Tapping a chip or "+ Add" opens the place sheet: pick the list, the reminder time and whether it reminds. This replaces the 14-cell grid of 6.3 (which had cells, a place sheet and reminder times).
- **Your lists, and when they run**: one card for each list with its name, time, steps and minutes, and the seven letters M T W T F S S. A **filled** letter means the list runs on that day: a morning list in the morning place of that day, an evening list in the evening place. Tapping a letter puts the list on that day, or takes it off when it is already there. If another list was in that place, it is **replaced**.
- Right under the week, one card holds **Days away** (16.2) and the switch **Public holidays walk Sunday's lists** (16.3).
- A list card's time is its first day's reminder time. A letter put on keeps that time and that day's reminder on/off; a list on no day says "not planned". When a letter replaces another list, a strip says "<day> <part> was “<old>”; now “<new>”."
- Lists are sorted mornings first, then evenings, each by name.
- **Copy a day** stays: touch a day's name (16.8). Its quick buttons are unchanged.
- The list editor, the step library and the step editor (6.3) are unchanged, except 17.4.
- iPad: the three columns of 6.3 stay; the left column holds the new Week and lists.

### 17.4 Duplicate and Ready-made: kept only after Save (fix)
- 0.2/0.3: touch and hold a list, pick **Duplicate**, press **Cancel** in the copy, and the copy stayed in the plan anyway.
- 0.4: a copy made with Duplicate is a draft. It is stored only when **Save** is pressed; **Cancel** throws it away. The same holds for a list made with **Ready-made** (16.8). (The Duplicate button inside a list editor follows the same rule.)

### 17.5 The step card
- New **Back** button: goes one step back and takes back that step's Done or Skip (the step is open again). The card now has Back, Skip and Done.
- After **Done**, the green strip shows two clear buttons: **Add a note** (pencil; 16.5 note) and **Not done** (4.3). Before, only "Not done" was easy to see and the note button, called "Note", was easy to miss. (Changed in 0.6.4, see 25.)
- **Skip** now asks a clear question, "Why skip?", with the reasons **Busy**, **Not needed today**, **Later**, **Other**. A button **Skip the whole walk-through** skips every step still open with one reason and ends the walk-through (it then shows as finished; History shows those steps as skipped with that reason). Before, the reasons (no time, not needed, later) were a small strip after the skip.
- **Add a step for today** (16.5) has a **New step** button at the top. A step made there is placed after the current step for today only, and is also kept in the step library.

### 17.6 More apps a step can open
- **Fantastical**: a new app in the catalog (`fantastical`, colour `B8323C`, pages Today `x-fantastical3://show?date=today` and Tomorrow `…date=tomorrow`). Settings has "Calendar steps open: Calendar | Fantastical" (this device only, key `calendar.fantastical`). With Fantastical chosen, any `calshow:` address (calendar steps, the Calendar tile) opens Fantastical on today — in the evening on tomorrow (`AppCatalog.calendarLink`). Apple Calendar's old second page "Fantastical" (`x-fantastical://`) is gone from its page list; a step that already uses it keeps working.
- **Garmin Connect**: a new app in the catalog (`garmin`, colour `1E3A5F`, address `gcm-ciq://`, the only scheme Garmin documents; not yet tried on a real iPhone). `x-fantastical3` and `gcm-ciq` are added to `LSApplicationQueriesSchemes`.

### 17.7 Board
- **6 small tiles in a row** whenever the Board is at least 600 points wide (measured, so every iPad gets 6; Split View narrower than that gets 3). iPhone stays at 3 (16.6).
- The 7-day line now shows on **every** tile size; on a small tile it takes the place of the small picture, on a wide or large one it sits above it (a picture that is itself a line is not drawn twice). Wealth, Habits, Sleep, Training and PackTrack have one in the example figures; real ones come where those apps leave a `week` in their glance file (16.7), Sleep from Apple Health.
- Tiles and steps of the owner's own apps show the **real app icon** (`App/Resources/AppIcons/appicon-<key>.png`, 180 px, copied from each app's own 1024 icon; `AppIconView`). Apple's apps, Fantastical, Garmin Connect, "another app" and a step with its own symbol keep the SF Symbol in the app's colour. The new sign is "A real app icon".
- The Morning / Evening switch uses yellow and lilac (17.1).

### 17.8 Garmin sleep tip
- Last night's sleep only reaches Apple Health after Garmin Connect was opened. Walk Through cannot make Garmin sync by itself.
- The example and ready-made **morning** lists (7, 16.8) therefore start with a step "Garmin Connect: Sync last night's sleep" (id `step_garmin`, app Garmin Connect, must, 1 minute, Sleep tile).
- How it works has the short part `garmin` ("Garmin sleep tip") saying this in 4 lines.

### 17.9 How it works and signs
- Part `week` is titled "Plan" and has 5 lines for the new Plan; part `run` mentions Back, "Add a note", "Not done" and the skip question; part `board` mentions the real icons; part `step` mentions Fantastical and Garmin Connect; Today and the Board name the colours yellow and lilac. Every part keeps 1 to 5 lines.
- Signs: `morning` and `evening` now carry the yellow and lilac; new `dayletter` (filled day letter = the list runs that day), `addchip` (dashed "+ Add" = nothing planned here; replaces the old `empty`), `appicon` (real app icon = that app). `week7` reads "On a tile: the last (or next) seven days".
- The guide pictures keep their names and circle positions; they are renewed by the picture round.

### 17.10 Fixed in 0.4
- Duplicate / Ready-made kept a copy after Cancel (17.4).
- iPad Board showed only 3 small tiles a row (17.7).
- "Add a note" was not easy to see after Done (17.5).
- The skip reason went unnoticed (17.5).
- The iPad picture test stopped at the list editor's Cancel: the step sheet stood over it. The test now closes the step first and starts Plan afresh for the list-card picture.

### 17.12 Run rules (WalkCore)
- `Run.back()`: the step just before the first open one (or the last step when all are behind) is open again; its reason is cleared; nil on step 1. On this device it is kept open (not ticked by itself again).
- `Run.skipRest(reason:)`: every open step is skipped with that reason; the walk-through ends.
- `StepResult.reasons` = busy, not needed today, later, other. Older records keep their words.
- `WeekPlan.days(of:part:)`, `usualTime(of:part:)`, `setDay(_:list:part:on:)` (returns the list it replaced). Tests: Rules04Tests (3).

### 17.11 Version
- `project.yml`: MARKETING_VERSION 0.4, CURRENT_PROJECT_VERSION 4. What's new has an entry "0.4" (6.7). The saved file stays format 2 (16.9).

## 18. 0.4.1 additions (build 5, 8 Dec 2026)
- New catalog app `instructions` "Instructions", colour `E6007A` (pink, like its app icon), symbol `number.square.fill`, default tile none, one link Open: `amsinstructions://` (`AppCatalog.instructionsOpen`). It sits before Apple Health, so the catalog has 25 apps.
- AMS Instructions got the scheme `amsinstructions` in its build of 8 Dec 2026 (Info.plist CFBundleURLTypes, `onOpenURL` in the app). Plain open only: the app shows where it was; there are no page addresses yet. An older Instructions build does not answer the link.
- `project.yml`: `amsinstructions` added to `LSApplicationQueriesSchemes` (before `x-apple-health`).
- Real app icon `App/Resources/AppIcons/appicon-instructions.png`, 180 × 180, scaled from the Instructions app icon (white # on pink).
- Test: `Rules04Tests.testInstructionsCanBeOpened` (link, name, not teal, unique colours, 25 apps).
- `project.yml`: MARKETING_VERSION 0.4.1, CURRENT_PROJECT_VERSION 5. What's new has an entry "0.4.1". The saved file stays format 2.

## 19. 0.5 additions (build 6, 8 Dec 2026)
- `AppCatalog.stepLink(link, fantastical:, part:)` replaces the direct `calendarLink` call in `Walk.open`: Calendar → Fantastical as before; in the morning `amstracking://today` → `amstracking://yesterday`. The "did not open" message names Fantastical only when the address became a Fantastical one.
- Daily link check: `Walk.checkLinks()` runs from `cameBack()` (every return to the front); at most once per calendar day while all answer, every time while a warning shows (so it clears once fixed). Apps = `AppCatalog.appsInPlan(data)` (steps with a link in lists placed in the week plan, catalog order), each tested with `canOpenURL` on its first link (schemes in LSApplicationQueriesSchemes). Message = `AppCatalog.linkWarning`, shown as a red (Theme.warn) NoticeStrip `today-link-warning` under the problem strip. Limit: canOpenURL proves only that an app owns the scheme, not that it handles the page.
- Tracking 2.5 writes `Glance/habits.json` (figure "4 of 6", line "Open: …", dots, doneToday). Nothing changed here: the existing GlanceFile reading shows it on the tile and on the step; doneToday ticks the step by itself.
- Tests: Rules05Tests (2).

## 20. 0.5.1 additions (build 7, 16 Dec 2026)
- New catalog app `stopcomplaining` "Stop Complaining", colour `AF52DE` (purple), symbol `circle.circle.fill`, default tile `complaints`. Links: Open `amsstop://` (`AppCatalog.stopOpen`), Evening check `amsstop://evening`, I complained `amsstop://complained`, Today `amsstop://today`. It sits before Apple Health: the catalog has 26 apps. No course yet (CourseTests skips it).
- `project.yml` + Info.plist: `amsstop` in `LSApplicationQueriesSchemes` (before `x-apple-health`). Real app icon `App/Resources/AppIcons/appicon-stopcomplaining.png`, 180 × 180, scaled from the Stop Complaining app icon.
- New tile `complaints` "Complaint-free" (app stopcomplaining, source .app) → 16 tiles. AMS Stop Complaining 0.1 writes `Documents/Glance/complaints.json` into Walk Through's iCloud container (`iCloud.com.schabbauer.AMSWalkThrough`, also assigned to bundle id com.schabbauer.AMSStopComplaining): tile, figure "7 of 21", line "Longest run N days", bar 0…1, doneToday = tonight's evening check is filled, updated. Demo figures: "7 of 21", "Longest run 4 days", bar 0.33.
- Rule change for ALL Glance files: `doneToday` ticks a step only when `updated` is on the same walk day as now (days turn at 04:00, this device's calendar). `updated` may carry fractional seconds. Each Glance read first clears old app figures (not in demo), so a removed or stale file leaves nothing behind. A file without `updated`, or from yesterday, still shows its figures (36 h rule unchanged) but ticks nothing. Before 0.5.1 a doneToday up to 36 h old counted.
- Guide: figures part names Stop Complaining; Signs has "Purple ring in a ring". What's new entry "0.5.1".
- Tests: Rules051Tests (1). `project.yml`: MARKETING_VERSION 0.5.1, CURRENT_PROJECT_VERSION 7. Saved file stays format 2.

## 21. 0.6 additions (build 8, 21 Dec 2026) — the live Board, his note "Walkthrough"

**Steps.** His handwritten note listed 20 apps to walk through. Catalog now has 29 apps (30 since 0.6.1, see §22): new `orderjourney` (Order Journey, `amsorderjourney://`, CC5A71, box.truck.fill), `inventory` (Inventory, `amsinventory://`, 8C6D1F, archivebox.fill), `backup` (Backup Manager, `amsbackup://today` + `amsbackup://session`, 5D6B7A, externaldrive.fill); Ferment Log got its link `amsfermentlog://` (bare link opens the app; checked in Ferment Log 7.8.1). Schemes added to LSApplicationQueriesSchemes. Not possible yet: AMS Expenses (the app registers no link scheme — needs its own release first); "Alongside" (unknown app, asked him).

**Glance file, new optional fields** (`GlanceFile`, all optional, old files still read):
- `needsYou` Bool — the tile says "Needs you" (white capsule), gets a white edge and is shown first (`BoardOrder.shown`; his saved order is never changed, only the shown order; while dragging his own order shows).
- `change` String + `trend` "up"|"down"|"flat" — the change since yesterday; a change without a trend counts as flat. Drawn as arrow + words under the line (the line then takes one row).
- `details` [String] — up to 5 non-empty lines for the tile card.
- `day` "yyyy-MM-dd" — written by the senders, not read yet.
Senders from 21 Dec 2026: Financial Steward (wealth, budget), Triathlon Training (training), Health Mgt 1.5.9 (health: doses today, no names), Ferment Log 7.8.1 (ferment: jars going, ready/burp/taste = needsYou), Big 12S 3.4 (new tile `big12s`: three good things today, never needsYou). Each sender needs `iCloud.com.schabbauer.AMSWalkThrough` assigned to its bundle id in Apple's developer site.

**New tiles** (21 in all): `big12s` (app), `steps`, `move`, `heart` (Apple Health, phone), `daylight` (phone). `TileCatalog.new06` is added once at the end of both Boards (`BoardPlan.adding`, per device flag `board.added06`; adding is idempotent, so two devices cannot double them).
- Steps: today so far, bar against 10 000, week = thousands per day, change vs yesterday's whole day.
- Move: active kcal today; goal from today's activity summary (watch rings) — bar and "of N kcal goal" only with a goal; reaching the goal = nothingOpen.
- Heart: resting pulse today (falls back to yesterday's when today has none yet, then no change is shown), HRV = average of the last 24 h.
- Sleep: change against the night before.
- Daylight: NOAA sun formula on the device (`Daylight.sun`), rough place of the weather (rounded 0.1°), nothing sent; none in polar night / midnight sun. Needs the weather permission.
- Health permission: one ask for sleep, steps, active energy, resting HR, HRV, activity summary; Settings row "Sleep and body from Apple Health" (flag `tiles.bodyAsked`, so 0.5 users are asked once more).

**Now card** (top of the Board, `NowStrip.items`, re-worked every minute with TimelineView): (1) the event under way "X until 10:30" or the next timed event today "Dentist in 42 min"; (2) rain/snow: "Rain from 14:00", "Snow now, until 13:00", or "Dry for the rest of today" (today's hourly forecast, ≥ 0.2 mm); (3) "Sunrise 08:44" before sunrise, "Sunset 14:48, in 3 h 30" before sunset, nothing after. Max three items; the card hides when empty. Needs calendar / weather permissions for its parts.

**Progress card**: only on the Board of the current part of the day, not on a day away, only when a list is planned. Ring = ticked share; words `WalkProgress.words`: "4 of 7 done · 1 skipped · Next: PARAGON", "All 7 steps done", "Not started yet". Button "Start" / "Go on" (part colour: yellow with dark brown words, lilac with white) goes to Today; hidden when finished.

**Tile card** (`TileDetail`, sheet, medium/large): tap on a tile WITH figures; a tile without figures still opens its app. The tile large, "Last 7 days" bars with narrow day letters (today full colour), the details lines, "Figures from <date>", full-colour "Open <App>" button, Done. Touch and hold keeps the Course menu.

**Other**: "Tomorrow at a glance" only on the evening Board. The Board refreshes when the app comes forward. Guide: Board lines + circle 3; signs "Needs you", arrow, ring, Now.

## 22. 0.6.1 (21 Dec 2026) — Alongside as a step
- New catalog app `alongside`: name "Alongside", SF Symbol person.2.fill, colour E3A33B (amber), one link "Open" = `amsalongside://`, no tile. 30 apps in all.
- `amsalongside` is added to LSApplicationQueriesSchemes, so a step can tell whether Alongside is installed.
- The link exists only from Alongside 1.0.1 (4) on (iPhone/iPad). With an older Alongside the step opens nothing, like any app that is not installed.

## 23. 0.6.2 (26 Dec 2026) — a tap on a reminder no longer crashes
- The notification delegate uses the forms with a completion handler and calls it on the main thread. The `async` forms answered from a background thread and UIKit stopped the app (seen in AMS Stop Complaining, 24 and 26 Dec 2026). Nothing else changed. No data rule changed, so no new data test.

## 24. 0.6.3 (26 Dec 2026) — reminders
- "Later" waits until the system has taken the new reminder before it answers iOS.
- Settings › Reminders looks at the system's permission each time it opens and shows the existing orange line when it is refused.
- Switching off takes the planned reminders away on a background thread.

## 25. 0.6.4 (27 Dec 2026) — a calmer step card, links to the real apps
- Step card: "About X min left" only (no "Step N of M"; the bars at the top show the place). The panel with the tile's figures is gone from the card for every step; figures stay on the Board, in the step rows and in the self-tick rule. Smallest height 360 pt (440 before).
- iPhone "Next" row: badge and "Next · <title>", no second line. Rows elsewhere keep theirs.
- After Done, the green strip has two buttons of one size and look (card colour, green ink; below the name when the text size is above the standard one; at least 28 pt high, room to tap 6 pt larger): "Note" (`square.and.pencil`, `run-note`) and "Not done" (`arrow.uturn.backward`, `run-not-done`).
- Replaced apps (`AppCatalog.replaced`): `packtrack` → `orderjourney`, `apnea` → `breathcold`. A saved step is changed when it is READ (`Step.init(from:)`): app, link (`currentLink`) and the title only if it was exactly "PackTrack". No time stamp is touched and reading twice gives the same, so devices agree. An open result of today's walk-through follows; ticked and skipped results stay as they were.
- The tile `packtrack` keeps its key (his Boards name it) and is called Order Journey.
- CountDown opens `amscountdown://`. CountDown 0.1.1 does not answer it yet: then the web page opens (`AppCatalog.fallback`, `LinkOpener`), and the link checks do not warn about it; "Test all links" says "Web page" there.
- 29 apps. `amsbreathcold` and `amscountdown` are in LSApplicationQueriesSchemes, `amsapnea` is out.

## 26. 0.6.5 (31 Dec 2026) — six new apps can be steps
- Catalog: `tryit` (`amstryit://`, 34407F), `formcheck` (`amsformcheck://`, A0522D), `places` (`amsplaces://`, D08A00), `paperin` (`amspaperin://`, 9A5B9E), `podcastnotes` (`amspodcastnotes://`, 5B8EDA), `homewatch` (`amshomewatch://`, 295DC8). 35 apps (29 before). Real icons in `App/Resources/AppIcons`. No tiles, no courses. All six schemes are in LSApplicationQueriesSchemes.
- Only Form Check and Podcast Notes answer their address today. For all six, `AppCatalog.fallback` gives the app's TestFlight page (`itms-beta://beta.itunes.apple.com/v1/app/<number>`, numbers in `AppCatalog.testFlight`) when nothing answers. The daily link check does not warn about an app with a fallback.
- "Test all links": the words for an app that does not answer come from `AppCatalog.standIn`: "TestFlight", "Web page" (CountDown) or "Not here".
- AMS Usage Meter is a Mac menu bar app and cannot be opened from an iPhone or iPad: not in the catalog.
- A step that got only as far as TestFlight never ticks itself on return (`LinkOpener.open(toTestFlight:)` ends the waiting); a line says to press Done.
- An older version on another device shows such a step as "Another app"; editing and saving it there loses its app.
- No default list changed: no step is added by itself.

## 27. 0.6.6 (31 Dec 2026) — four more apps can be steps
- Catalog: `garage` (`amsgarage://`, 4A6A8C, car.2.fill), `golf` (`amsgolf://`, 3E8E41, flag.fill), `justincase` (`amsjustincase://`, 7B3F6E, lifepreserver.fill), `reuse` (`amsreuse://`, 8861E3, arrow.3.trianglepath). 39 apps (35 before). Real icons in `App/Resources/AppIcons`, no tiles, no courses, all four schemes in LSApplicationQueriesSchemes, TestFlight page as in section 26.
- They answer since Garage 0.4.1, Golf Companion 0.7.1, Just in Case 0.2.2 and Reuse Companion 0.4.1, and open as they were left.
- This replaces the line in section 26 about who answers: Try It 0.2.1, Places We Like 0.2.1, Paper In 0.1.1 and Home Watch 0.1.1 answer too.

## 28. 0.6.7 (31 Dec 2026) — boxes you can see
- Every typed field has one box (`SeenBox`, `.textFieldStyle(.seen)` on the root view and on every field itself, so sheets have it too): 8 × 5 pt padding, 7 pt corners, white by day, white 10 % at night, a visible line. The step library's search keeps its own card; alerts are Apple's own.

## 29. 0.6.8 (1 Jan 2027) — a search in every long list
The shared list `SearchPick` (`App/Sources/SearchPick.swift`, copied unchanged from AMS-Claude-Rules) and its matching: every typed word must be found, capitals and accents do not matter, names that begin with what was typed come first.
- **Step editor, app grid:** the grid stays; above it a field "Search apps" (`step-app-search`, cross to empty). "No app, just a tick" is gone while typing unless it matches; "Another app" always stays. The chosen app stays chosen even while hidden.
- **Step editor, tile grid:** the same, "Search tiles" (`step-tile-search`); a tile is also found by its app's name; "None" like "No app"; a line says when nothing matches.
- **Board, Tiles sheet:** the same field on top (`tiles-search`) filters both sections and keeps their order; rows cannot be dragged while searching.
- **Today, "Walk another list now"** (`today-other-list`): opens the searchable list (each row: name, part of the day; rows `today-list-row-<name>`).
- **Plan, "Which list":** a field "Search lists" (`place-search`) above the rows once there are more than ten lists.
- The grids' matching is `GridPick` (`App/Sources/PickFilter.swift`). Tests: `UnitTests/SearchPickTests.swift`, `testSearchAboveTheGrids`.
