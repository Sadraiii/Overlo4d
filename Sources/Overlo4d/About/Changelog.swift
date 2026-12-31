import SwiftUI
import Overlo4dKit

enum AppVersion {
    static var number: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "–" }
    static var build: String { Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "–" }
}

struct ChangelogEntry: Identifiable {
    var id: String { version }
    let version: String
    let date: DateComponents
    let changes: [String]
}

/// What changed in each build. Add an entry, and bump the version in both Info.plists, for every release.
enum Changelog {
    /// The entries this build lists. The store build has no peptide tracker, so it doesn't mention it.
    static var shown: [ChangelogEntry] {
        #if APP_STORE
        entries.compactMap { entry in
            let changes = entry.changes.filter { !$0.hasPrefix("Peptides") }
            return changes.isEmpty ? nil : ChangelogEntry(version: entry.version, date: entry.date, changes: changes)
        }
        #else
        entries
        #endif
    }

    static let entries: [ChangelogEntry] = [
        ChangelogEntry(version: "0.38", date: DateComponents(year: 2026, month: 12, day: 31), changes: [
            "Share a plan or a program as a QR code or a file, and add ones sent to you. Your weights and notes stay out unless you switch them on.",
            "Set weekly set targets for each muscle on the Training load screen.",
            "Plan a deload week ahead of time.",
            "Finished and stopped programs move to Past programs, with what they added to each lift.",
            "New milestones for food, protein, water and sleep streaks.",
            "Share your records, a milestone or a month as a picture.",
            "Exercise charts can show 3 months, 1 year or everything, and you can touch them to read a day.",
            "Swipe a food to the right to keep it as a favourite.",
            "A new reminder for when your muscles have recovered, off until you switch it on.",
            "Fixed: the title of the large Reps widget was cut off.",
        ]),
        ChangelogEntry(version: "0.37", date: DateComponents(year: 2026, month: 12, day: 31), changes: [
            "Fixed: sleep and body entries could be lost after the app was started in the background on a locked phone.",
            "Fixed: \"Workout still running\" could arrive while you were still ticking sets.",
            "Apple Watch: assisted, timed and distance sets are saved properly, you can fill in sets that had no planned numbers, and deload weeks have fewer sets (TestFlight and App Store).",
            "Siri asks for your weight in your own unit (TestFlight and App Store).",
            "The monthly report's sets per week are right before the month ends, and the 90-day Health page includes older sleep.",
        ]),
        ChangelogEntry(version: "0.36", date: DateComponents(year: 2026, month: 12, day: 31), changes: [
            "Progress has a new Health page: training, food, water, sleep, weight and activity over 7, 30 or 90 days. Choose what it shows.",
            "Body weight can be shown in pounds. It follows the weight unit in Settings.",
            "Food goals can give training days their own calories, and past days keep the goal they had.",
            "Build your own recipes and log them by the serving. Saved meals can be edited.",
            "Copy a meal from any earlier day, and see streaks for protein and water.",
            "Set a target weight for an exercise and follow it on Progress.",
            "Monthly reports, food in the weekly recap, sets per muscle over 12 weeks and an effort (RPE) chart.",
            "Replace exercise suggests similar ones first and keeps your rep targets.",
        ]),
        ChangelogEntry(version: "0.35", date: DateComponents(year: 2026, month: 12, day: 31), changes: [
            "All reminders are in one place: Settings › Reminders › Notifications. Tapping one opens the right screen.",
            "New reminders, all off until you switch them on: water, protein, keeping your streak and a workout left running.",
            "Training days can each have their own time and plan, and can be added to your calendar.",
            "Meal reminders skip meals you already logged, and quiet hours keep the app's own nudges away at night.",
            "New widgets: Today, Recovery, Sleep, Daily dashboard, Milestones and Water.",
            "Apple Watch app: start a plan, tick sets, feel when rest is over, see your heart rate, and add a watch face complication (TestFlight and App Store).",
            "A water button on the widget, Siri phrases and Control Center buttons (TestFlight and App Store).",
            "Built-in exercises keep the same identity on every phone, failed saves are reported, and share images leave Apple Health numbers off unless you switch them on.",
            "The weight chart includes weights you log in the app, and scanned barcodes work offline afterwards.",
        ]),
        ChangelogEntry(version: "0.34", date: DateComponents(year: 2026, month: 12, day: 30), changes: [
            "The screen stays awake during a workout. Turn it off in Settings › Training.",
            "After a workout from a plan, Update plan saves what you changed.",
            "Search finds words in any order and short forms such as RDL, OHP and DB, and recent exercises come first.",
            "Rep ranges: pick one from an exercise's ••• menu to add reps first, then weight.",
            "Lock Screen and Dynamic Island buttons to tick a set, change the rest or skip it (TestFlight and App Store).",
            "Settings has a privacy policy, a support link and a health note.",
            "Fixes: neck and shin exercises no longer count as trap or calf sets, and training advice claims less.",
        ]),
        ChangelogEntry(version: "0.33", date: DateComponents(year: 2026, month: 12, day: 28), changes: [
            "15 new exercises with 3D demos, for 694 built in.",
            "Legs: Safety Bar Squat, Overhead Squat, Glute-Ham Raise, Standing Leg Curl and Single-Leg Extension.",
            "Smith machine: Hip Thrust, Romanian Deadlift and Split Squat.",
            "Upper body: Push Press, Paused Bench Press, Reverse Grip Lat Pulldown, Band Pull-Apart, Incline Cable Fly, Cable Preacher Curl and EZ Bar Overhead Extension.",
        ]),
        ChangelogEntry(version: "0.32", date: DateComponents(year: 2026, month: 12, day: 28), changes: [
            "What it trains on an exercise now uses the same 3D body as the demo, male or female.",
            "Tap a muscle on the body, or its name, to see only that one.",
        ]),
        ChangelogEntry(version: "0.31", date: DateComponents(year: 2026, month: 12, day: 28), changes: [
            "The built-in food list grew from 64 to 308 foods, grouped by kind, all usable offline.",
            "Nearly all now have saturated fat, salt, fibre and sugar, from USDA FoodData Central.",
            "Some values changed: chicken thigh is now without skin, and Greek yogurt is now fat free.",
        ]),
        ChangelogEntry(version: "0.30", date: DateComponents(year: 2026, month: 12, day: 27), changes: [
            "The 3D demo now looks like the rest of the app, with simpler controls.",
            "The drawn figure, the photos and Workout API are gone. The app deletes its saved API key and drawings.",
            "Custom exercises and a few built-in ones have no demo, only the muscles they train.",
        ]),
        ChangelogEntry(version: "0.29", date: DateComponents(year: 2026, month: 12, day: 27), changes: [
            "3D exercise demos, on a male or female body. Drag to turn, pinch to zoom, slow it down or step through it.",
            "Switch between correct form and common mistakes, and tap a muscle to see only that one.",
            "550 new exercises, for 679 built in.",
            "The app is much bigger, because the 3D exercises are inside it and work offline.",
        ]),
        ChangelogEntry(version: "0.28", date: DateComponents(year: 2026, month: 12, day: 23), changes: [
            "The AI coach is gone: no more AI feedback, chat, AI-written programs or Claude connector. The app deletes its saved API key.",
            "The training load check stays, as Training load on Home.",
            "Strength programs are Juggernaut or a 4–8 week block. Programs you already have still work.",
            "The review at the top of each weekly recap is now called Weekly report.",
        ]),
        ChangelogEntry(version: "0.27", date: DateComponents(year: 2026, month: 12, day: 23), changes: [
            "Exercise animations: the figure is redrawn to match the new muscle figure.",
        ]),
        ChangelogEntry(version: "0.26", date: DateComponents(year: 2026, month: 12, day: 23), changes: [
            "Muscle figure: redrawn, with stronger colours and an outline so it's much easier to see.",
            "Muscles are easier to tap, and VoiceOver and the exercise editor can pick them from a list.",
            "Muscle sets now count only ticked sets, not cardio. Squat-type lifts no longer count for hamstrings.",
            "Recovery: clearer colours, tap any muscle to see its status, and it stays up to date.",
        ]),
        ChangelogEntry(version: "0.25", date: DateComponents(year: 2026, month: 12, day: 23), changes: [
            "History: the month calendar no longer leaves days blank.",
        ]),
        ChangelogEntry(version: "0.24", date: DateComponents(year: 2026, month: 12, day: 23), changes: [
            "The workout summary only says it's in Apple Health once it really is.",
        ]),
        ChangelogEntry(version: "0.23", date: DateComponents(year: 2026, month: 12, day: 23), changes: [
            "Easier to tap: small buttons, tabs, chips and arrows across the app now have larger touch areas.",
            "Nothing is lost by accident: the app asks before discarding plan or program edits, removing keys, or deleting foods and photos.",
            "Search and barcode errors have Try again and Cancel, and a denied camera links to Settings.",
            "Clearer empty screens in History, Progress, Records, Recaps and the exercise picker.",
            "Better VoiceOver labels on charts and buttons, and long names wrap instead of being cut off.",
        ]),
        ChangelogEntry(version: "0.22", date: DateComponents(year: 2026, month: 12, day: 23), changes: [
            "Exercise animations: most movements redone, with better positions, benches and machines.",
            "Burpees, cycling, rowing, walking and running now show the whole motion.",
            "The animated figure is much easier to see in light and dark mode.",
            "Decline press, incline chest press, pec deck, seated dip, side plank and chest supported row have their own animations.",
        ]),
        ChangelogEntry(version: "0.21", date: DateComponents(year: 2026, month: 12, day: 23), changes: [
            "Workouts: added exercises keep your warm-ups as warm-ups, the duration can be typed again, and warm-up weights are right in pounds.",
            "Supersets: the Lock Screen and workout bar show the right next exercise.",
            "Deload: suggestions and predictions no longer build on lighter weeks, program days keep all their sets, and ending a deload early no longer counts last week.",
            "Weekly recap: the current week isn't judged before it's over, and set counts leave out warm-ups.",
            "Cardio and programs: typed numbers are saved even if you don't close the keypad, and editing a session keeps its exact distance.",
            "Timers, rep counter undo, rest shortcut, training reminders and first-time records behave as expected.",
        ]),
        ChangelogEntry(version: "0.20", date: DateComponents(year: 2026, month: 12, day: 23), changes: [
            "Backup can include progress photos. Turn on \"Include progress photos\" in Settings › Backup before moving to a new install.",
            "Apple Health: after restoring on a new install, workouts, cardio and food the old app saved aren't counted twice.",
            "Food: the diary moves to the new day after midnight, copying a meal ends a fast, and the barcode scanner asks for the camera.",
            "Sleep: a typed night is no longer replaced by Good night / I'm up, and a short nap no longer hides a full night.",
            "Body: an out-of-range typo no longer deletes the day's reading, and typed values stay when you choose measurements.",
            "Peptides: fixes to the vial count, missed entries and reminder times.",
            "Export and import keep RPE and Strong workout lengths, and the JSON export now includes cardio and pinned notes.",
            "\"Time to train\" no longer fires during a workout.",
        ]),
        ChangelogEntry(version: "0.19", date: DateComponents(year: 2026, month: 11, day: 19), changes: [
            "Peptides: cycles with weeks on and off, so nothing is due in an off week and each card shows the week you're in.",
            "Peptides: spare vials (starting a new vial takes one), how long ago the vial was mixed against the days you set, and a warning when it runs low.",
            "Peptides: log what you actually drew with − and +, and how you felt from 1 to 5.",
            "Peptides: a calendar of entries with your training days ringed, how much you stuck to the schedule, and workouts a week and body weight since you started against the time before.",
            "Peptides: optional reminders on the days something is due. The notification only says \"You have a reminder.\"",
        ]),
        ChangelogEntry(version: "0.18", date: DateComponents(year: 2026, month: 11, day: 19), changes: [
            "The Training widget shows your weekly goal, like \"2 of 4\", on the Home Screen and Lock Screen.",
            "Fixed: deleting a workout left Overlo4d's copy of it in Apple Health. It now goes too; a Watch session linked to it stays.",
            "Fixed: workouts from Apple Health in History showed a Delete button that did nothing. They can't be swiped away now, since they belong to Health.",
            "Fixed: a custom exercise could be deleted while it was in the workout you were doing.",
            "Backups now keep your exercise demo choices and the Workout API animation you picked per exercise.",
        ]),
        ChangelogEntry(version: "0.17", date: DateComponents(year: 2026, month: 11, day: 19), changes: [
            "Fixed: weights with a decimal comma, like 62,5, could turn into 625 when a set scrolled back into view. Set fields now use your phone's decimal mark and never change a value just by showing it.",
        ]),
        ChangelogEntry(version: "0.16", date: DateComponents(year: 2026, month: 11, day: 18), changes: [
            "Fixed: the app could freeze when you finished or closed a workout, most often with the keyboard up. Finish and the close button now put the keyboard away first.",
        ]),
        ChangelogEntry(version: "0.15", date: DateComponents(year: 2026, month: 11, day: 18), changes: [
            "Fixed: a workout opened from Home could not be closed. Workouts and plans open like other screens again, with a back button and a swipe from the edge.",
            "Empty workout: start one straight from Home, under Start workout. The start sheet says \"Start empty workout\" when that is picked.",
            "History › + › Past workout adds a workout you did without the app: set the time, add exercises and sets, and save.",
        ]),
        ChangelogEntry(version: "0.14", date: DateComponents(year: 2026, month: 11, day: 18), changes: [
            "Shortcuts can now log for you: a glass of water, your body weight, reps on the rep counter, or a rest timer, without opening a screen. A short note confirms it. Links are in Settings › Siri and Shortcuts.",
            "With Open X-Callback URL in Shortcuts, the shortcut waits for Overlo4d and carries on afterwards, with what was logged as its result. Starting a plan by name works the same way.",
            "The workout bar above the tabs turns into the rest timer between sets, with a draining ring, the next exercise and the countdown, then a green \"Go\".",
            "The tab bar shrinks while you scroll down, so lists get more room.",
            "Dynamic Island tidied up: only small text sits beside the camera, and the set ring, exercise and time fit underneath.",
        ]),
        ChangelogEntry(version: "0.13", date: DateComponents(year: 2026, month: 11, day: 18), changes: [
            "Dynamic Island and Lock Screen: a ring drains around the rest timer, a paused rest shows the time left, and a saved workout leaves a short summary on the Lock Screen for 15 minutes. Tapping it opens the workout you're doing, not Home.",
            "Switch the Lock Screen and Dynamic Island off in Settings › Training if you'd rather not see them.",
            "Rest timer: a ring shows the time left, and when it runs out it turns green and says \"Rest over\" before sliding away. Its sound can be turned off in Settings; the phone still vibrates.",
            "Finishing a workout fades into the summary: the numbers count up, new records are called out at the top, and a firmer tap tells you it's saved.",
            "Sets, drop sets, warm-ups and exercises slide in and out, and \"Up next\" moves to the next exercise smoothly.",
            "Workout and plan cards grow into their screens and press in when touched. Buttons fade when they can't be used, and the number you're typing in is outlined.",
            "With Reduce Motion on, all of this fades instead of moving.",
        ]),
        ChangelogEntry(version: "0.12", date: DateComponents(year: 2026, month: 11, day: 14), changes: [
            "Kilograms or pounds: pick your unit in Settings › Units. Every weight, the suggestions, the plate calculator (45 lb bar and plates), the 1RM table and programs follow it. Your log stays as it is.",
            "Cardio: log a run, walk, ride, row, swim and more from Home or History with time, distance, effort and a note. Pace or speed and calories are worked out for you, and sessions count towards your week and streak.",
            "Cardio is saved to Apple Health as the right kind of workout, with its distance. Health asks once for permission to write distance.",
            "Undo in History: swipe a workout or cardio session away and you get a few seconds to put it back.",
            "Prediction on every lift: where your estimated 1RM is heading in 4 and 12 weeks, when you reach the next round number, and which sets would beat your record today.",
            "Deload weeks: Home tells you when one is due, after many hard weeks in a row, lifts slipping back or very high effort. Start it and for seven days workouts begin with fewer sets and suggest about 10% less weight.",
            "Weekly report: each weekly recap opens with a score, what went well, what to keep an eye on and up to three things to do next week. It works offline.",
            "Reminders in Settings: choose your training days and a time, get a nudge after a break of your choosing, and a note when the weekly report is ready. Today's reminder is skipped once you have trained.",
            "Import from Strong, Hevy or an Overlo4d spreadsheet in Settings › Your data. You see what will be added first, workouts already in your log are skipped, and unknown exercises become your own.",
            "Siri and Shortcuts: links in Settings start a workout, a plan by name, the cardio log, the rep counter and more from the Shortcuts app, the Action Button or by voice.",
            "Hold the app icon on the Home Screen for Start workout, Log cardio and Rep counter.",
            "The exercise figure moves more naturally. Knees, hips and elbows bend in one smooth line with no seams, and each rep starts and stops gently with a short pause at both ends.",
        ]),
        ChangelogEntry(version: "0.11", date: DateComponents(year: 2026, month: 11, day: 12), changes: [
            "Progression: each exercise shows what to aim for today from your last sessions. More weight once every set hit its reps, the same weight while reps are missing, one more go after a max-effort set, and 10% lighter after three stuck sessions. Tap Use to fill the sets.",
            "The step follows the equipment (2.5 kg on bars, 2 kg on dumbbells, 5 kg on heavy machines), or pick your own in Settings › Training, where suggestions can also be switched off.",
            "The Previous column now pairs warm-ups with warm-ups and working sets with working sets, so an extra warm-up no longer shifts every row.",
            "Minus and plus buttons above the keyboard change the weight or reps one step at a time, starting from last time's value.",
            "Rest timer: pause and resume, +15 and +30, a bar for the time left and what comes next. It keeps its end time, so it is right again after the app was closed, and it ends on any screen.",
            "Supersets of three are called giant sets and four or more circuits, each with a letter (Superset A). After every set the next exercise is marked Up next and scrolled into view.",
            "Jump to any exercise from the list button at the top of a workout, with the sets done for each.",
            "Add a drop set from the set number menu: it lands right after the set, about 20% lighter.",
            "Finish no longer asks when every set is ticked off, and says how many sets are left when some aren't.",
            "Typing in a workout no longer rewrites the whole log on every key; ticked sets are still saved at once.",
            "Add set copies assistance and distance too.",
            "Up next on Home and in the start sheet: the plan that has waited longest and whose muscles are rested.",
            "Ready-made routines in Plans: full body, upper / lower, push / pull / legs, dumbbells only and bodyweight. Each adds one plan per day, starting from the weights you last lifted.",
            "Weekly goal: set how many workouts you aim for in Settings › Training and see it on the week card.",
            "Progress › Trends: pick 4 weeks, 12 weeks, 6 months or a year and see workouts, volume, sets, records and session length against the same time before, the estimated 1RM of your most trained lifts, how your sets split over push, pull, legs and core, and workouts per month.",
            "The workout summary compares volume, sets and time with the last session of the same plan.",
            "Edit Home: hide cards you don't use and drag the rest into your order.",
            "The body figure is redrawn: a smooth outline with separate heads for the quads, hamstrings, calves, forearms and triceps, plus collarbones, kneecaps and spine.",
            "Worked muscles pulse on the exercise screen and when you pick a muscle on the workout card, the primary ones hardest. Still when Reduce Motion is on.",
            "The animated exercise figure is now a muscled body instead of a stick figure. It shows the primary, secondary and tertiary muscles in colour, glowing as the lift gets heavy, and moves the way the lift is done: bar over the midfoot in squats and deadlifts, a straight bar path in presses and rows, elbows tucked on the bench.",
            "Peptides, in Settings › Private: a reconstitution calculator for U-100 syringes (concentration, amount per unit, units to draw, portions per vial) with a syringe gauge, a log with site rotation, vial countdown and its own JSON export and import. It stays out of widgets and the iCloud backup.",
        ]),
        ChangelogEntry(version: "0.10", date: DateComponents(year: 2026, month: 11, day: 7), changes: [
            "Recovery: Home shows which muscles are still recovering and what's ready to train, on the body figure. Tap it for every muscle with the time it's ready again.",
            "Milestones for workouts, weight lifted, time trained, best streak and records, each with levels and how far you are from the next. New ones show on the workout summary.",
            "Consistency: the last six months of training days on one grid in Progress.",
            "Pin a note to an exercise (seat height, grip, cues) and see it every time you do it.",
            "Replace an exercise during a workout when the machine is taken, keeping the sets.",
            "Log effort as RPE on any set from the set number menu. It shows on the set and in History.",
            "The workout screen shows your totals on a card with a bar for how many sets are ticked off.",
            "New exercise demo style: an animated figure drawn in your accent colour, with the worked body parts lit up. Every built-in exercise has one, it works offline and in dark mode, and exercises you make get one when their name says what they are (squat, row, curl…).",
            "Switch between Figure, Photos and Drawings on the exercise screen, or pick your favourite in Settings › Exercise demos.",
            "Photos now fade smoothly between the start and end position, with a Start / End label.",
            "Exercise lists show a zoomed-in body figure with the trained muscles lit up, and name the primary muscles first and the secondary ones after.",
            "The exercise screen opens with What it trains: a large front and back figure with the muscles as coloured chips, then How to do it.",
            "Demos keep one size while loading or switching style, use less memory, and show a Try again button when a download fails.",
        ]),
        ChangelogEntry(version: "0.9", date: DateComponents(year: 2026, month: 10, day: 30), changes: [
            "Widgets: redrawn in the new look, with a large Training widget (last workout and 8 weeks of training) and a large Food widget (calories, macros, water and fast).",
            "Lock Screen: new Training inline and week-ring widgets, and all widgets stay readable when the Home Screen is tinted or clear and in StandBy.",
            "Widgets: the streak now ends on its own if you miss a week, and the Food widget no longer refreshes over and over.",
            "Body: log waist, chest, hips, arms, thighs, calves, neck, shoulders and body fat, with a chart and the change for each.",
            "Pick which measurements you track, with how-to-measure tips. Body fat and waist sync with Apple Health.",
            "Progress photos: front, side and back, from the camera or your library, with last time's photo shown to line up the pose. Kept in the app only.",
            "Compare two days side by side or with a slider, see how weight and measurements changed in between, and share the before and after.",
            "Food: a Nutrition screen for the day or the last 7 days, with your macro split against the goal and fibre, sugar, saturated fat and salt against daily guidelines.",
            "Foods get a rating dot (great, good, OK now and then, best kept small) in search and on the food screen.",
            "Saturated fat and salt are read from Open Food Facts, USDA and Spoonacular, and can be typed in for your own foods.",
            "The week chart shows how far over or under your goal and maintenance you were, and the weight change that adds up to.",
            "Food goals show your daily deficit and the date you'd reach your goal weight.",
            "New look: cleaner white cards, sentence-case headings, a calmer Home with a greeting, a simpler week card, one row of tools and Today and Training sections.",
            "Exercise animations from Workout API: add your key in Settings to see how each exercise is done on its screen, as a still in exercise lists, and in a sheet from the badge during a workout. Switch between Movement and Muscles, or pick a different animation if the match is off. Each one is downloaded once and kept on the phone.",
            "Every built-in exercise (except burpees) now shows how it's done even without a key: start and end photos from the public-domain Free Exercise DB, flipping back and forth. The photos ship with the app, so they work offline.",
            "Muscle view remade: the body is one soft figure, muscles are shaded in your accent colour (primary, secondary, tertiary), and the Muscles worked card has a bigger figure with sets bars. Tap a muscle on the figure or in the list to pick it out.",
        ]),
        ChangelogEntry(version: "0.8", date: DateComponents(year: 2026, month: 10, day: 27), changes: [
            "Sleep: naps are kept apart from the night, so a nap on the sofa no longer spoils the score.",
            "Nights are tagged for you from late workouts, big late meals and late coffee in the food diary.",
            "See how much more you lift after a good night than after a short one.",
            "Spots weekend lie-ins that throw your body clock off on Mondays.",
            "Optional morning check-in and caffeine cut-off reminders.",
            "Exercise details: primary, secondary and tertiary muscles each in their own colour on the body figure, plus grip and force type.",
            "Food search adds everyday foods from USDA FoodData Central, with lab-measured nutrition.",
            "Recipes from Spoonacular with calories and macros per serving. Log a serving in one tap (needs a free key).",
            "Save a meal you eat often and log it again in one tap.",
            "Weight: log it or use Apple Health, set a goal weight, and see your trend and when you'll reach it.",
            "Food can be saved to Apple Health.",
            "Optional reminders to log breakfast, lunch and dinner.",
            "Danish products: packaged-food search can show only products sold in Denmark, with Danish names.",
            "Fasting timer with 12:12 to 20:4 and one-meal-a-day plans. Logging food ends the fast.",
            "Food widget for the home and lock screen: calories left, macros, water and your fast.",
            "Strength programs: Juggernaut 16 weeks or a 4–8 week block, with phases, deloads and the weights filled in for every day.",
            "Rep-out sets in a program raise your training max for the next weeks automatically.",
            "Edit a program after making it: name, training maxes, day names and accessories.",
            "Workouts show the muscles they work on the body figure, with sets per muscle, while you train, on the summary and in History.",
            "Edit a workout's date, start, end and duration, during the workout (tap the start time) or later in History. Workouts past midnight are handled.",
            "Export: the training log shows sets per muscle group for each workout and the muscle group beside every exercise, marks edited times, and the export screen shows the muscles worked in the period.",
            "Rest timer on the lock screen and Dynamic Island: a big countdown with a bar that drains, the next exercise and set, and \"Rest over\" when it's time to lift, even with the app closed.",
            "Backup to iCloud Drive: pick a folder once and everything is backed up when you leave the app, so a new iPhone can restore it from Settings. Restores can be undone.",
        ]),
        ChangelogEntry(version: "0.7", date: DateComponents(year: 2026, month: 10, day: 26), changes: [
            "Food tracker: log breakfast, lunch, dinner and snacks, with calories and macros left for the day.",
            "Search millions of foods from Open Food Facts, or scan a barcode.",
            "Calorie and macro goals worked out from your body, activity and goal. Exercise from Apple Health adds to the day.",
            "Quick add, your own foods, copy a meal from yesterday, a water tracker and the last 7 days.",
            "Sleep: nights from Apple Health with stages and a sleep score, or tap Good night and I'm up, or log them yourself.",
            "A sleep goal and alarm time set your bedtime, with wind-down and bedtime reminders and a wind-down checklist.",
            "Tag nights (late caffeine, late workout…) to see what helps you sleep, and get tips from the last two weeks.",
            "Last night's sleep tells you whether to train as planned or go lighter.",
        ]),
        ChangelogEntry(version: "0.6", date: DateComponents(year: 2026, month: 10, day: 16), changes: [
            "Supersets: link exercises so the rest timer starts after the last one.",
            "New exercise types: weighted and assisted bodyweight, and distance with time and pace.",
            "Time is entered like a timer: type 2500 for 25:00.",
            "Workouts from Apple Watch and other apps show in History and the calendar.",
            "A Watch workout recorded during an Overlo4d workout is merged into it instead of being saved twice.",
            "Weekly recap on Home each Monday, and for past weeks in Progress.",
        ]),
        ChangelogEntry(version: "0.5", date: DateComponents(year: 2026, month: 10, day: 15), changes: [
            "Plans have their own tab.",
            "Reps moved to a card on Home. Tap it for the counter.",
            "126 exercises, up from 54, with machine, cable and Smith machine versions.",
            "Each exercise shows the muscles it works on a front and back figure.",
            "Create, edit and delete your own exercises. Pick their muscles on the figure.",
            "Filter exercises by muscle group and equipment.",
            "Progress shows which muscles you trained in the last 30 days.",
            "Version number and changelog in Settings.",
            "Less text on Home, plans and exercises. Exercise notes are added from the menu.",
        ]),
        ChangelogEntry(version: "0.4", date: DateComponents(year: 2026, month: 10, day: 15), changes: [
            "Plans: saved workouts that compare each set with the last session.",
            "Suggested weight based on last time.",
            "Interval timer and plate calculator.",
            "Month calendar in History.",
        ]),
        ChangelogEntry(version: "0.3", date: DateComponents(year: 2026, month: 10, day: 15), changes: [
            "New name and icon.",
            "Apple Health: steps, energy and body weight. Workouts are saved to Health.",
            "Share workouts, weeks and reps as Instagram stories.",
        ]),
        ChangelogEntry(version: "0.2", date: DateComponents(year: 2026, month: 10, day: 15), changes: [
            "Workout logging with sets, rest timer, records, history and progress charts.",
            "New design with accent colours and dark mode.",
            "Live Activity and training widget.",
        ]),
        ChangelogEntry(version: "0.1", date: DateComponents(year: 2026, month: 10, day: 15), changes: [
            "Rep counter with home and lock screen widgets.",
        ]),
    ]
}

struct ChangelogView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Changelog.shown) { entry in
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(entry.version).display(26)
                            if entry.version == AppVersion.number {
                                StatusPill(text: "Installed")
                            }
                            Spacer()
                            if let date = Calendar.current.date(from: entry.date) {
                                Text(date.formatted(.dateTime.day().month(.abbreviated).year())).eyebrow(10.5)
                            }
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(entry.changes, id: \.self) { change in
                                HStack(alignment: .top, spacing: 10) {
                                    Circle()
                                        .fill(Theme.accent)
                                        .frame(width: 5, height: 5)
                                        .padding(.top, 8)
                                    Text(change)
                                        .font(Typo.body(15))
                                        .foregroundStyle(Theme.ink)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                    .card()
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .navigationTitle("Changelog")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The changelog on its own, opened from the update banner on Home.
struct ChangelogSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ChangelogView()
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done", systemImage: "checkmark") { dismiss() }
                    }
                }
        }
    }
}

/// Version and changelog link in Settings.
struct AboutSection: View {
    private static let privacyURL = URL(string: "https://github.com/Sadraiii/Overlo4d/blob/main/PRIVACY.md")!
    private static let supportURL = URL(string: "https://github.com/Sadraiii/Overlo4d/issues")!

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("About").eyebrow(11.5)
            VStack(spacing: 0) {
                HStack {
                    Text("Version").font(Typo.body(15, .semibold))
                    Spacer()
                    Text("\(AppVersion.number) (\(AppVersion.build))")
                        .font(Typo.body(15))
                        .foregroundStyle(Theme.ink3)
                }
                .padding(14)
                Rectangle().fill(Theme.line).frame(height: 1)
                NavigationLink {
                    ChangelogView()
                } label: {
                    HStack {
                        Text("Changelog").font(Typo.body(15, .semibold))
                        Spacer()
                        Image(systemName: "chevron.right").accessibilityHidden(true)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.ink3)
                    }
                    .foregroundStyle(Theme.ink)
                    .padding(14)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                Rectangle().fill(Theme.line).frame(height: 1)
                linkRow("Privacy policy", to: Self.privacyURL)
                Rectangle().fill(Theme.line).frame(height: 1)
                linkRow("Support", to: Self.supportURL)
                Rectangle().fill(Theme.line).frame(height: 1)
                NavigationLink {
                    AcknowledgementsView()
                } label: {
                    HStack {
                        Text("Acknowledgements").font(Typo.body(15, .semibold))
                        Spacer()
                        Image(systemName: "chevron.right").accessibilityHidden(true)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.ink3)
                    }
                    .foregroundStyle(Theme.ink)
                    .padding(14)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
            .card(padding: 0, cornerRadius: 18)
            Text("Overlo4d is not a medical device. Check with a doctor before you change how you train or eat.")
                .font(Typo.body(12.5))
                .foregroundStyle(Theme.ink3)
        }
    }

    private func linkRow(_ title: String, to url: URL) -> some View {
        Link(destination: url) {
            HStack {
                Text(title).font(Typo.body(15, .semibold))
                Spacer()
                Image(systemName: "arrow.up.right").accessibilityHidden(true)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.ink3)
            }
            .foregroundStyle(Theme.ink)
            .padding(14)
            .contentShape(.rect)
        }
    }
}
