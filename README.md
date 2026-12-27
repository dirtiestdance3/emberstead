# Emberstead

A cozy pixel-art homestead for iPhone and Mac that grows when you keep up with your schedule, workouts, study and chores.

![The homestead in autumn](Docs/homestead.png)

## Put it on your Mac and iPhone

You need a Mac with the free Xcode app, and an Apple account. Allow about an hour, most of it downloading.

1. **Install Xcode** from the Mac App Store. Open it once and let it install the iOS and macOS components it offers.
2. **Get the project.** In Xcode choose *Clone Git Repository*, sign in to GitHub, and pick this repository.
3. **Add your Apple account.** Xcode, Settings, Accounts, then the + button.
4. **Choose your team.** Click the blue *Emberstead* project at the top of the file list, open *Signing & Capabilities*, and pick your name under *Team*. Do it for both targets: *Emberstead* and *EmbersteadWidget*. The app's identifiers adjust themselves.
5. **Run it on the Mac.** Pick *My Mac* in the toolbar and press the Run button. To keep it, drag *Emberstead* from Xcode's *Product, Show Build Folder in Finder* into Applications.
6. **Run it on the iPhone.** Connect the phone by cable and tap *Trust*. Turn on *Settings, Privacy & Security, Developer Mode* (the phone restarts). Pick the phone in Xcode's toolbar and press Run. The first time, the phone asks you to trust yourself: *Settings, General, VPN & Device Management*.

With a free Apple account the iPhone app stops opening after 7 days. Press Run again to renew it; nothing is lost. A paid Apple Developer membership stretches that to a year. The Mac app has the same limit.

## Keep both devices in sync

1. In the Files app or Finder, make a folder in iCloud Drive, for example *Emberstead*.
2. On the device you set up first: Settings (on *Cottage*, tap your coach's picture), *Choose folder*, and pick it.
3. On the other device: on the welcome screen choose *I already play on another device* and pick the same folder.

Each device writes only its own file there and reads the others, so nothing gets overwritten. Changes arrive when iCloud delivers them, usually within a minute, and the app checks whenever you open it and once a minute while it is open.

## Goals

Tap **+ Goal** and say it in your own words: "Save $2,000 by June 30", "Journal every day for 30 days". Emberstead fills in the rest as a SMART goal (specific, measurable, achievable, relevant, time-bound), and any part can be changed with a tap. The *Add a task* line on the first page works the same way for tasks: "Gym mon wed fri at 5:30pm".

Under the SMART card is **WOOP**, for the days you don't feel like it. The *wish* is the goal itself. You add the *outcome* you want, the *obstacle* most likely to stop you and your *plan* for when it does. It's optional, it shows on the goal's page, and *Edit* changes it.

A goal can be:

- **One thing to finish**, like sending an application
- **A number to reach**, like savings, weight or books, that you log as it changes
- **A habit**, as days in a row or good weeks
- **Something that adds up**, like miles or hours, counted from your quests
- **A long journey** in steps, with dates years away if you like

Pick an icon, one of nine lands for its trail and one of four paths. Everything is sized easy, medium or hard, and XP and coins follow from that.

Steps that are due appear with the day's tasks. *Medium term* and *Long term* hold the goals themselves, and *The year at a glance* shows every goal from start to finish. [Nine example goals](Docs/Example%20Goals.json).

## Finding your way

- **Tasks** opens first. *Today* lists what's left, with a line to add more. *Lists* sorts everything by goal. *Medium term* and *Long term* hold your goals. Tap any of them for its trail, its numbers and its settings.
- **Calendar** shows a week and the day you pick. Tap the month's name for the whole month.
- **Cottage** is the game: energy, chores, the shop and the book. Tap your coach's picture for clothes, progress and settings.

## Getting things done

Ticking a quest stamps the box, sends its coins to your numbers and shows how far your goals moved, with an Undo. Each quest in a day sounds a little higher than the last. Swipe a quest left, or hold it (right-click on a Mac), for a short version, tomorrow or skip. Number goals have one-tap amounts such as **+$25**.

Reaching a goal plays its finale: the last stretch of the trail, a flag, fireworks and the story of how you got there. It leaves a statue by the cottage. Tap it to see that day again.

A new homestead starts with five gentle habits, an empty board or a routine file.

## Lists and reminders

*Lists*, on the Tasks page, works like Apple's Reminders. *Scheduled*, *Flagged*, *All* and *Completed* fill themselves, and every goal under way has a list of its own, for the medium term and the long. The same list is at the bottom of the goal's page. What you add there without a date stays without one until it's done. Tasks a goal already counts show up on its list by themselves.

Under *Edit*, a task can have:

- **A list**, a **flag** and a **priority**
- **A reminder**, from the moment it starts to a week before
- **A place**, to be reminded when you arrive or leave (set on iPhone, up to 15 at a time)
- **A link**, along with the notes, steps, times and repeats it always had

Swipe a task left on a list to flag it, bring it to today or remove it. A one-time task you missed stays under *Late* for 30 days. Reminders you set yourself come even when the coach's *Key moments* are off.

Finding a place by name uses Apple's map search. Your location is only used for that and for the reminder. The place itself is saved with your homestead and in the routine file.

## The cottage

Every finished quest gives one energy to spend on the Cottage page. Tap your patch to plant and water, the pond to fish, the coop to feed the hens, the yard to stoke the fire, or your coach for this week's wish. The book keeps everything you've grown and caught. It pays a few coins, never as much as quests do.

The cottage also has health. A kept day adds 20 to 40, a missed one takes 10 to 35, and goal steps that run late hold it back. As it drops, the color drains out of the app, crops wilt, crows and rain move in, the fire goes out and the music slows. A few good days bring it all back. Levels and coins are never lost, and rest days don't count against you. The rules are in `Core/Cottage.swift`.

After your first goal, your coach walks you round the app. *Show me around again* is under Settings (on *Cottage*, tap your coach's picture).

## Practice run

*See how it all plays out* under Long term starts a practice run on a copy of your homestead. Play days forward one at a time, a week at a time or all the way, and change goals as you go. Your real homestead isn't touched.

## Music

Three original 8-bit pieces, written as notes in `Core/Chiptune.swift` and played by a small synthesizer: a calm one for the opening and setting things up, a brighter one for everything else, and a low one for when the cottage has been let go. The note button turns it off, and on iPhone the silent switch does too.

## The routine file

Your whole routine lives in one readable file, `Emberstead Routine.json`, in the sync folder. Change the file and the app follows within seconds. Change something in the app and the file follows.

- `Emberstead Routine Guide.md`, saved next to it, explains every field with examples.
- If a change can't be read, `Emberstead Routine Problems.txt` appears with line numbers, and the last good routine stays active.
- `Earlier Routines` keeps the last 30 versions.
- New here? Give [AGENT.md](AGENT.md) to an AI assistant. It interviews you and writes the file for you.
- To switch routines, use *Load a routine* under Settings (on *Cottage*, tap your coach's picture), or replace the contents of the file. [A different example to try](Docs/Example%20Routine.json).

For tools that understand JSON Schema, there is [Docs/routine.schema.json](Docs/routine.schema.json).

## How the game works

- **Streak:** one short workout and one 15-minute study session keep the fire lit on any day.
- **Missing a day** wilts the crops and resets the fire. You never lose XP, levels, coins or items.
- **Rest tokens** cover sick days and travel.
- **Trails** are the long goals. Bosses are race day, exams and applications.
- **Coins** buy clothes, decorations, and real rewards that you name and price yourself.

## For development

| Folder | What's in it |
| --- | --- |
| `Core` | Game rules, the plan, story, coach lines, sync and all pixel art. Plain Swift, no Apple frameworks. |
| `App` | The SwiftUI app |
| `Widget` | The Home Screen and desktop widget |
| `Shared` | Fonts used by both ([Jersey](Shared/Fonts/OFL.txt), SIL Open Font License) |
| `Tests` | Tests for `Core`: `swift test` |
| `Tools` | `swift run ArtPreview out` writes the art as PNG files; `screenshots.sh` photographs every page of a build |

The app has no plan of its own. Everything comes from the journal, and `Core/Sample.swift` holds a made-up routine for demos and tests. `Core/Routine.swift` turns that into the routine file and back, and `Core/RoutineSync.swift` decides which side changed.

To open the app on sample progress without touching your save, add launch arguments: `-demo 24 -demoTime 1105 -tab calendar -view month`. Add `-intro 1` to see the opening, `-practice 1` for a practice run, `-routine <file>` to play a different routine, `-demoMissed 3` to see a neglected cottage, or `-tour 5` for a stop on the tour. `-demo new` is a first launch that saves nothing.
