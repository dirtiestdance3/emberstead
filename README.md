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
2. On the device you set up first: Coach, Settings, *Choose folder*, and pick it.
3. On the other device: on the welcome screen choose *I already play on another device* and pick the same folder.

Each device writes only its own file there and reads the others, so nothing gets overwritten. Changes arrive when iCloud delivers them, usually within a minute, and the app checks whenever you open it and once a minute while it is open.

## Goals

Tap *New goal* on Today or Trails, or add one to the routine file. A goal can be:

- **One thing to finish**, like sending an application
- **A number to reach**, like savings, weight or books, that you log as it changes
- **A habit**, as days in a row or good weeks
- **Something that adds up**, like miles or hours, counted from your quests
- **A long journey** in steps, with dates years away if you like

Steps that are due appear on the day itself. The week shows what you're doing for each goal, the month shows milestones and everything under way, and the year shows every goal from start to finish. [Nine example goals](Docs/Example%20Goals.json).

## The routine file

Your whole routine lives in one readable file, `Emberstead Routine.json`, in the sync folder. Change the file and the app follows within seconds. Change something in the app and the file follows.

- `Emberstead Routine Guide.md`, saved next to it, explains every field with examples.
- If a change can't be read, `Emberstead Routine Problems.txt` appears with line numbers, and the last good routine stays active.
- `Earlier Routines` keeps the last 30 versions.
- To switch routines, use *Load a routine* under Coach, Settings, or replace the contents of the file. [A different example to try](Docs/Example%20Routine.json).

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

The starting plan lives in `Core/Plan.swift`, and the journal lays every later change over it. `Core/Routine.swift` turns that into the routine file and back, and `Core/RoutineSync.swift` decides which side changed.

To open the app on sample progress without touching your save, add launch arguments: `-demo 24 -demoTime 1105 -tab calendar -view Month`.
