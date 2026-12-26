/// The guide saved next to the routine file. Every example in it is checked by the tests.
public enum RoutineGuide {
    public static let text = #"""
    # Emberstead Routine Guide

    `Emberstead Routine.json` holds your whole routine: schedule, goals, rewards and a few settings.

    - **Change the file and the app follows.** Save it, and Emberstead picks it up within a few seconds while it's open, or the next time you open it.
    - **Change something in the app and the file follows.** Both can change at once. Only the parts you touched are replaced, and if both changed the same thing, the file wins.
    - **Changes start today.** Past days, XP, coins and streaks stay as they are.
    - **Mistakes are safe.** If something can't be read, `Emberstead Routine Problems.txt` appears with the line numbers, and your last good routine stays active.
    - **Earlier versions** are in the `Earlier Routines` folder. To go back, use *Load a routine* in the app (Settings, under your coach's picture), or copy one over the main file.

    Any text editor works. You can also ask Claude to edit it: "Read the guide, then move my long run to Sunday at 7."

    ## The file

    ```json
    {
      "format": "emberstead-routine",
      "version": 1,
      "name": "My routine",
      "starts": "2027-01-04",
      "settings": { "bonusAreas": ["training", "study"], "dayStartsAt": "04:00", "reminders": true },
      "items": [
        {
          "title": "Morning run",
          "area": "training",
          "days": ["mon", "wed", "fri"],
          "time": "06:30",
          "ends": "07:15",
          "effort": "hard",
          "keepsStreak": true,
          "tag": "run"
        }
      ],
      "goals": [],
      "rewards": [ { "title": "Takeout night", "size": "medium" } ]
    }
    ```

    You can leave whole sections out. Whatever is missing stays as it is in the app. An empty list, `[]`, clears that section.

    | Field | Meaning |
    | --- | --- |
    | `name` | What the routine is called |
    | `starts` | Optional. Until this day, the coach treats things as a warm-up |
    | `settings.bonusAreas` | Areas that earn half again as much XP |
    | `settings.dayStartsAt` | The full hour a new day begins, `"00:00"` to `"10:00"`. Earlier times count as the night before |
    | `settings.reminders` | `true` or `false` |
    | `stamp` | Written by the app. Leave it alone |

    ## Items: everything on your schedule

    Every item needs a `title`, an `area`, and one way of saying when it happens.

    | Field | Meaning |
    | --- | --- |
    | `id` | The app's name for the item. Keep it when you edit an item. Leave it out for new ones |
    | `title` | What you see |
    | `area` | `training`, `study`, `career`, `chores`, `meals`, `rest`, `people`, `play` or `work` |
    | `icon` | Optional. A picture to use instead of the area's |
    | `quest` | `false` for things that are just on the timeline and earn nothing, like a work shift |
    | `time`, `ends` | Like `"17:45"`. Leave both out for "any time". An end before the start means the next morning |
    | `effort` | `easy`, `medium` or `hard`. XP and coins follow from it |
    | `keepsStreak` | `true` on training or study that counts toward the minimum day |
    | `notes`, `steps` | A sentence, and a checklist: `["Vacuum", "Trash out"]` |
    | `rounds` | More than 1 makes a counter, such as 3 study sessions |
    | `minutes`, `miles` | How much it adds to your totals |
    | `tag` | Groups items so goals can count them. `run`, `longrun` and `race` get a shoe. `bed` is lights out |
    | `health` | Let Apple Health check it off: `{ "run": 3 }` miles, `{ "strength": 30 }` minutes, or `{ "bedtime": "22:15" }` |
    | `from`, `until` | First and last day, like `"2027-02-01"` |
    | `skip` | Days to leave out: `["2027-04-10"]` |
    | `goal` | The `id` of a goal, to put the item on that goal's list. It doesn't count toward the goal unless its `tag` does |
    | `flag`, `priority` | `true` to flag it, and `low`, `medium` or `high` |
    | `remind` | Minutes before its `time` to send a reminder, from 0 to 10080 (a week). Without a `time`, it counts back from 0900 |
    | `place` | A reminder at a place, on iPhone: `{ "name": "Hardware store", "latitude": 41.25, "longitude": -96, "radius": 150, "when": "arriving" }`. `radius` is in meters, and `when` can also be `leaving` |
    | `link` | A web address to open from the item |

    Use exactly one of these for when it happens:

    | Field | Example |
    | --- | --- |
    | `days` | `["mon", "thu"]`, `"weekdays"`, `"weekends"` or `"every day"` |
    | `date` | `"2027-04-10"` for something that happens once |
    | `everyDays` with `startingOn` | `14` and `"2027-01-04"` for every other week, counted from that day |
    | `monthlyOn` | `1` for the first of each month. `31` means the last day |
    | `firstOfMonth` | `"sat"` for the first Saturday of each month |
    | `someday` | `true` for something without a date. It waits on its list until it's done |

    ```json
    {
      "items": [
        { "title": "Night shift", "area": "work", "quest": false, "days": ["thu", "fri", "sat"], "time": "19:00", "ends": "07:30" },
        { "title": "Change the sheets", "area": "chores", "everyDays": 14, "startingOn": "2027-01-09", "steps": ["Strip the bed", "Start the wash"] },
        { "title": "Pay rent", "area": "chores", "monthlyOn": 1, "effort": "medium" },
        { "title": "Spanish cards", "area": "study", "days": "every day", "rounds": 3, "minutes": 45, "keepsStreak": true, "tag": "spanish" },
        { "title": "Dentist", "area": "rest", "date": "2027-03-02", "time": "14:00" },
        { "title": "Lights out", "area": "rest", "days": "weekdays", "time": "22:00", "tag": "bed", "health": { "bedtime": "22:15" } },
        { "title": "Compare phrasebooks", "area": "study", "someday": true, "priority": "low", "link": "https://example.com" },
        { "title": "Return the drill", "area": "chores", "date": "2027-03-06", "time": "10:00", "flag": true, "remind": 60,
          "place": { "name": "Hardware store", "latitude": 41.25, "longitude": -96, "when": "arriving" } }
      ]
    }
    ```

    ## Goals: from this week to years away

    A goal is a trail, and its `steps` are the stops along it. A small goal can have just one step. Goals show up with today's tasks when something is due or their quests are on the board, in the calendar across their dates, and in full under Medium term and Long term.

    | Goal field | Meaning |
    | --- | --- |
    | `title`, `subtitle`, `area` | Its name, a line about why, and which part of life it belongs to |
    | `icon` | Optional. Its picture, such as `jar`, `run` or `laptop` |
    | `theme` | Optional. The land its trail crosses: `meadow`, `blossom`, `autumn`, `snow`, `desert`, `beach`, `night` or `ember` |
    | `layout` | Optional. The shape of the path: `winding`, `switchback`, `staircase` or `straight` |
    | `outcome`, `obstacle`, `plan` | Optional. How it will feel to get there, what's likely to get in the way, and what you'll do when it does |
    | `starts` | Optional. When you set out, for the calendar |
    | `steps` | In order. Each has a `title`, and can have a `summary`, a `date` and a `boss` |
    | `effort` | On a step: `easy`, `medium` or `hard`. A boss pays extra |

    **How a step finishes.** Pick one:

    | For | Write | Example |
    | --- | --- | --- |
    | Something you tick off | `"done": false` | Send an application, pass an exam |
    | A number you log | `"amount": { "start": 0, "target": 2000, "unit": "$", "now": 0 }` | Savings up, weight or debt down, books read, percent done |
    | Doing something so many times | `"finish": { "tags": ["gym"], "times": 20 }` | 20 gym visits |
    | Adding up distance or time | `"finish": { "tags": ["run"], "miles": 100 }` or `"hours": 50` | 100 miles, 50 hours of practice |
    | A streak | `"finish": { "tags": ["journal"], "daysInARow": 30 }` | 30 days without a miss. Rest days and unscheduled days don't break it |
    | A steady habit | `"finish": { "tags": ["gym"], "timesPerWeek": 3, "weeks": 8 }` | 3 times a week for 8 weeks |

    `finish` counts items by their `tag`, so give the item the same tag. `from` sets when counting starts, and `to` when it ends. To log a new number, change `now`.

    With a `date`, the app also shows whether you're on pace and what it takes each week.

    **Bosses** make a step a fight. With only a name, the step's own progress wears the boss down. You can also use `tags` with `times`, or `studyHours`. `art` is one of `giant`, `warden`, `tangle`, `beast`, `cloud`, `watcher`, `locksmith` or `keeper`.

    ```json
    {
      "goals": [
        {
          "title": "Send the application", "area": "career",
          "steps": [ { "title": "Send it", "date": "2027-01-15", "effort": "easy", "done": false } ]
        },
        {
          "title": "Emergency fund", "area": "chores",
          "steps": [
            {
              "title": "Save $2,000", "date": "2027-06-30", "effort": "hard",
              "amount": { "start": 0, "target": 2000, "unit": "$", "now": 0 },
              "boss": { "name": "The Rainy Day", "taunt": "It only comes when the jar is empty.", "art": "cloud" }
            }
          ]
        },
        {
          "title": "Speak Spanish", "subtitle": "Ready for the fall trip", "area": "study", "starts": "2027-01-04",
          "outcome": "I can chat with the waiter", "obstacle": "I'm too tired after work", "plan": "do five cards and stop there",
          "steps": [
            { "title": "First words", "summary": "Ten sessions.", "date": "2027-02-01", "finish": { "tags": ["spanish"], "times": 10 } },
            { "title": "Two weeks straight", "finish": { "tags": ["spanish"], "daysInARow": 14 } },
            { "title": "Fifty hours", "date": "2027-07-31", "finish": { "tags": ["spanish"], "hours": 50 } },
            { "title": "Order dinner", "summary": "The whole meal, no English.", "date": "2027-10-10", "done": false }
          ]
        }
      ]
    }
    ```

    ## Rewards

    Real treats, each `small`, `medium` or `big`. The app sets the price: a small one takes a few good days, a big one a month or more.

    ```json
    { "rewards": [ { "title": "Movie night", "size": "small" }, { "title": "New running shoes", "size": "big" } ] }
    ```

    ## Loading a completely different routine

    Replace the contents of the file, or use *Load a routine* in the app with any file in this format. If most of your items would be replaced, the app shows what would change and asks first.

    """#
}
