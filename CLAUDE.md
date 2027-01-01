# Overlo4d: project guide for Claude

Read this first. It replaces re-exploring the repo. Facts here were checked against `main` at v0.11 (build 11), 2026-11-14. If code disagrees, trust the code and fix this file.

## What it is
A gym tracker for iPhone (iOS 26.1+, Liquid Glass), built by one person (mahmud, GitHub `Sadraiii`). It grew from a workout logger into a training + food + sleep + body app. Everything is stored on the phone; there is no account and no backend. **No AI features** (user decision, 2026-12-23, for the App Store): the AI coach, its Claude API calls and its Cloudflare Worker connector were removed in 0.28. Don't add AI features back unless asked.

## Naming (important)
- Shown to the user as **Overlo4d** (4, not a). History: Tally → Overload → Overlo4d.
- Code names follow the app name since 2026-11-15: targets/modules `Overlo4d` (app), `Overlo4dKit`, `Overlo4dCore`, `Overlo4dWidget`; folders `Sources/Overlo4d*`, `Packages/Overlo4dCore`, `Support/Overlo4d*`. The tally-marks view is `TallyMarks` (it draws tally marks; not the old app name).
- **Kept on purpose, because changing them loses data on the phone. Don't rename unless asked:** bundle ID `com.mahmud.plusultra`; widget bundle ID `com.mahmud.plusultra.TallyWidget` (pinned with `bundleID:` in `xtool.yml`, otherwise xtool derives it from the product name and placed widgets vanish); App Group `group.com.mahmud.plusultra`; Keychain service `com.mahmud.tally.coach`; widget kinds `PlusUltraReps`, `PlusUltraTraining`, `OverloadFood`.
- URL scheme is `overlo4d://`; the old `tally://` is still registered and parsed (`AppLink.legacyScheme`) so old shortcuts keep working.
- Backups are named `Overlo4d Backup …json`; `BackupName.legacyPrefixes` still accepts `Overload Backup `.
- Repo: `github.com/Sadraiii/Overlo4d` (old `RepCounter` URL redirects; both clones in the cloud container are the same repo). The cloud clone folder may still be called `RepCounter`.

## Tech stack
- Swift 6 (tools 6.0), SwiftUI, Observation (`@Observable` stores), iOS 26.1 only. No third-party Swift packages (the 3D player is vendored source, below).
- `Package.swift` (root) defines products `Overlo4d` (app) and `Overlo4dWidget` (extension) plus targets `Overlo4dKit` and `Overlo4dPlayer`; dependency `Packages/Overlo4dCore` (path).
- Built and installed with **xtool** (`xtool.yml`), not Xcode. The user runs it in WSL (Ubuntu 24.04) on a Windows PC: `xtool dev` at the repo root with the iPhone plugged in (usbipd-win passthrough, admin PowerShell). No Mac.
- xtool consequences: no App Intents metadata → **no interactive widgets / Live Activity buttons**; App Group ID is rewritten at signing (read it from `embedded.mobileprovision`, see `SharedStorage.appGroupID`); no iCloud entitlement (backup uses a user-picked folder bookmark instead); the widget needs `-u _main` linker flag (see Package.swift).
- **TestFlight** (since 2026-12-23): `.github/workflows/testflight.yml` builds on GitHub's `xcode-27` runner (newest released Xcode 27, iOS 27 SDK) from `project.yml` (XcodeGen; `Overlo4d.xcodeproj` is generated, not committed), with real Xcode, because xtool output fails App Store validation. It runs on pushes to main that change `Support/Overlo4d-Info.plist` (every release) and by hand. CI deletes `CFBundleIcons` (the icon comes from `Support/Assets.xcassets`) and sets the build number to `<CFBundleVersion>.<run number>`. Signing is Xcode automatic signing with an App Store Connect API key (`-allowProvisioningUpdates`); secrets `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`, `APPLE_TEAM_ID`; without them the job only compiles, which is still the real compile check. The archive step reuses a saved development certificate (secrets `DEV_CERT_P12_BASE64`, `DEV_CERT_PASSWORD`, made with `scripts/signing/dev-certificate.sh`); without them each run creates a new one until Apple's limit is full. xtool signs as `XTL-<id>.com.mahmud.plusultra`, so the TestFlight app (`com.mahmud.plusultra`) is a separate app on the phone; data moves with Backup › Restore (peptides via their own export).
- Fonts: Big Shoulders Display (numbers only) and Schibsted Grotesk (headings/body), in `Resources/Fonts`, registered at runtime by `Theme.swift`.
- **3D exercise data** (about 300 MB, not in git): `scripts/exercises3d/fetch.sh` downloads the pinned talktofit-3d-exercises commit into `Resources/Exercise3D`. CI and `install.bat` run it; run it yourself before a plain `xtool dev` or `xtool dev build`.

## Two builds
`project.yml` (TestFlight and App Store) compiles with `APP_STORE`; xtool doesn't. In the store build:
- The peptide tracker is left out (`Peptides/` excluded): App Review guideline 1.4.2 limits dose calculators to approved bodies. Saved `peptides.json` is kept. The changelog hides its "Peptides…" lines. Guard any new reference to it with `#if !APP_STORE`.
- The workout Live Activity has buttons (`Sources/Overlo4dIntents`, in both app and widget targets; `Gym/LockScreenControls`). The intents run in the app and bump `GymStore.externalEdits` so the workout screen takes the change.

`PRIVACY.md` is linked from Settings › About; update it when data handling or a network service changes.

## Layout
```
Package.swift, xtool.yml, Support/ (Info plists + entitlements, version lives here)
Sources/Overlo4d/         app (SwiftUI), ~19k lines, one folder per feature (below)
Sources/Overlo4dKit/      shared by app + widget: Theme, SharedStorage, snapshots, Live Activity attributes, SharedViews
Sources/Overlo4dWidget/   Training/Food/Reps widgets + workout Live Activity
Sources/Overlo4dPlayer/   RealityKit 3D exercise player, vendored (MIT, Swift 5 mode; see its README)
Sources/Overlo4dIntents/  Lock Screen button intents (store build only)
Packages/Overlo4dCore/    pure-Swift logic + tests, builds and tests on Linux (7.5k lines, ~24 test files)
scripts/               anatomy.py (muscle figure), exercises3d/ (3D data fetch, catalogue generator), mockups/*.html + render.js (README screenshots, GIF recorders), render-icons.sh
docs/images/           README mockup PNGs
.github/workflows/tests.yml   CI: `swift test` for Overlo4dCore in swift:6.1-noble
```
**Rule of thumb:** anything with logic goes in Overlo4dCore (testable, `public`, `Sendable`, Codable, no UIKit/SwiftUI/HealthKit); stores, views, HealthKit, Keychain, notifications go in `Sources/Overlo4d`.

## Tabs and app shell
`Overlo4dApp.swift`: `RootView` TabView with Home, Plans, Start (opens `WorkoutFlowView`; becomes a play icon while a workout is active), History, Progress. A `WorkoutAccessory` mini-bar shows the active workout and, between sets, the rest ring and countdown (inline placement shows just the time); the tab bar minimizes on scroll. Stores are `@State` in `Overlo4dApp` and injected via environment: `GymStore`, `FoodStore`, `SleepStore`, `BodyStore`, `ProgramStore`, `BackupStore`. Deep links (`onOpenURL`): `overlo4d://reps`, `overlo4d://food`, `overlo4d://train`, `overlo4d://active` (see `AppLink`). Accent colour (10 choices) and light/dark/system are user settings (`Accent`, `AppearanceMode` in Overlo4dKit/Theme.swift, also in shared defaults for widgets).

## Data and storage
All JSON in the app's Documents folder unless noted. Every store loads at init and writes atomically; `StoreFile` (Overlo4dCore) keeps safety copies.
| File | Owner | Holds |
|---|---|---|
| `gym.json` | `GymStore` | `GymData`: exercises (`ExerciseDef`), finished `workouts`, `plans`, `activeWorkout`, `exerciseNotes` (pinned notes by exercise UUID string) |
| `food.json` | `FoodStore` | food log, own foods, water, goals, fasting, weights, recipes |
| `sleep.json` | `SleepStore` | hand-logged nights, tags, feelings |
| `body.json` | `BodyStore` | measurements (one `BodyEntry` per day) + photo metadata; photos are JPEGs (2048 px, file protection on) in `Documents/ProgressPhotos`, never in the photo library |
| `programs.json` | `ProgramStore` | strength programs and progress |
| `peptides.json` | `PeptideStore` (created only while the tracker is open) | peptide profiles + log; deliberately **not** in `BackupStore.documentFiles`, or widgets; own JSON export/import |
| `reps.json`, `activity.json`, `food-widget.json` | App Group container (`SharedStorage`) | quick-rep counters and snapshots the widgets read |

Core model (`Overlo4dCore/GymModels` and `Muscles`): `Workout` → `[WorkoutExercise]` (`exerciseID`, `restSeconds`, `notes`, `supersetID`) → `[WorkoutSet]` (`type` normal/warm-up/drop/failure, `weight`, `reps`, `seconds`, `assistance`, `meters`, `isDone`, `rpe`). `ExerciseDef` has `kind`, `equipment`, `primary/secondary/tertiaryMuscles`, `grip`, `force`. Weights are stored in kg (lb is a display setting, body weight included: `Fmt.body`). `Workout.programDay` links to a program day; `linkedHealthID/savedHealthID` link Apple Health.

**Adding a field to a Codable model: make it optional**, or decode it with `decodeIfPresent` in a hand-written `init(from:)` (as `FoodDiary` does). Swift's synthesized decoding ignores default values, so a missing non-optional field fails the whole file, which is then set aside and the app starts empty.

Data files are written with `Gym/DataWriter`, which warns the user when a write fails.

The app can be launched in the background while the phone is locked (notification buttons, widgets, Siri, the Watch). `sleep.json` and `body.json` can't be read then. **A new store must load with `StoreFile.load`, save nothing while `isUnreadable`, and be listed in `Overlo4dApp.reloadUnreadableStores`.**

UserDefaults settings (those that belong to the user are in `BackupStore.settingsKeys` and are backed up; add new ones there): `defaultRestSeconds`, `rest.autoStart`, `rest.sound`, `liveActivity.enabled`, `rest.endDate/total/pausedRemaining` (timer survives restarts), `training.weeklyGoal`, `progression.enabled`, `progression.step`, `home.layout`, `sleep.*`, `clock.*`, `exerciseDemo.body`, `backup.*`, `progress.range` (not backed up), `food.*`. Secrets (USDA/Spoonacular keys) live in the **Keychain** (`Gym/Keychain.swift`), are never committed and are not backed up.

## Features and where they live
**Workouts** (`Views/ActiveWorkoutView`, `ExerciseEditorSection`, `SetRow`, `StartWorkoutSheet`, `ExercisePicker`; `Gym/GymStore`, `RestTimer`, `LiveActivityManager`)
- Active workout edits a local copy, pushed via `GymStore.updateActive`; typing is debounced (`saveSoon`, 0.8 s), ticks save at once, `flush()` when scenePhase leaves active.
- Supersets/giant sets/circuits (`Overlo4dCore/Supersets`), "Up next" scroll, jump menu, drop sets, RPE per set, pinned notes (`Views/PinnedNote`), replace exercise (only when no set done), keyboard −/+ steppers (`FocusedValues.fieldStepper` in SetRow, read only by `KeyboardStepperBar`; `FieldStepper` is Equatable by field id + label because its closure changes every update: in 0.13–0.15 the whole workout screen read it, the likely cause of the hangs on Finish/Minimize), set number fields format/parse through `NumberInput` (Overlo4dCore, tested: locale decimal mark, no grouping, showing a value never writes it back), Previous column (`PreviousSets.match`), finish summary (`WorkoutSummaryView`, compares with last same-plan session).
- Rest timer: pause/resume, ±15/+30, persisted end time, local notification (sound optional, `rest.sound`), `RestDock` with a progress ring and a 2.5 s green "Rest over" (`RestTimer.justFinished`).
- Live Activity (`Gym/LiveActivityManager`, `Overlo4dWidget/WorkoutLiveActivity`, `Overlo4dKit/WorkoutActivity`): one activity per workout; `ContentState.phase(isStale:)` gives training / resting / restPaused / restOver / finished. Rest end is the stale date, so "Rest over" shows without the app; countdowns are system timer views, so updates are sent only on real changes. Finishing ends it with a summary kept 15 min on the Lock Screen (`.after`); discarding ends it at once; a relaunch re-attaches by start time (`resume`). Taps open `overlo4d://active` (the running workout, never starts one) or History once finished. Off switch: `liveActivity.enabled`. Layout: expanded island has only small text beside the camera (workout name left, `phase.label` right); the big row sits in the bottom region (`ExpandedIsland`: `SetsRing` "7/18" | exercise + set line | `BigTime`, sized per phase because timer text takes its longest width), plus `RestBar` while resting. Compact times are right-aligned in fixed widths; `ContentState.setLine` reads "Set 3 of 4 · 80 kg × 8" from `nextTarget` (filled by the manager via `Fmt.set` once the set has values). The manager takes `exercises: (UUID) -> ExerciseDef?` (pass `gym.exercise(_:)`). New `ContentState` fields must be optional. No buttons in it (xtool has no App Intents).
- Keep screen awake (`workout.keepAwake`), "Update plan" on the summary (`Gym/PlanUpdate`), exercise search (`Overlo4dCore/ExerciseSearch`: any word order, short forms) with a Recent section.
- Progression assistant (`Overlo4dCore/Progression`): increase / add reps / hold / deload (−10% after 3 stuck sessions), or double progression through `WorkoutExercise.repRange`; step by equipment (2.5 kg bars, 2 kg dumbbells, 5 kg machines), overridable in Settings › Training.

**Plans and programs** (`Views/PlansTab`, `PlanDetailView`, `PlanTemplateViews`; `Program/*`; `Overlo4dCore/Program`, `PlanTemplates`, `UpNext`)
- Plans = saved workout templates. Ready-made routines (full body, upper/lower, PPL, dumbbells, bodyweight; names must exist in `ExerciseLibrary`). "Up next" = plan waited longest with rested muscles.
- Strength programs: Juggernaut or block (`Source.coach` only marks programs the removed coach wrote); percentages of a training max (90% of 1RM), Squat/Bench/Deadlift/Press names in `Program.swift`; edited in `ProgramEditor`.

**Training load** (`Views/TrainingLoadViews`, `Gym/GymStore+TrainingLoad`; Overlo4dCore `TrainingLoad`): Home card (`HomeLayout` name `coach`, kept so saved layouts keep their order) and screen with load flags and weekly sets per muscle.

**History / Progress** (`HistoryView`, `MonthCalendar`, `RecordsView`, `ProgressTabView`, `TrendsViews`, `RecapView`, `MilestoneViews`, `RecoveryViews`; Overlo4dCore `Trends`, `Recap`, `Milestones`, `Recovery`, `Strength`)
- PRs (`RecordKind`), weekly recap, Trends (4w/12w/6m/1y vs previous period, est. 1RM per lift, push/pull/legs/core balance, per-month counts), milestones with tiers + longest streak + six-month consistency grid, muscle recovery (24 h + 6 h per hard set, clamp 24–72 h, sessions <12 h apart merge).

**Exercises and muscles** (`Exercises/*`, `Gym/ExerciseLibrary`; `scripts/anatomy.py`)
- `AnatomyFigure` draws front/back muscle figure from point lists generated by `scripts/anatomy.py` into `AnatomyShapes.swift`; roles primary/secondary/tertiary, per-muscle `shades:`, volume heat, animated contraction (off with Reduce Motion). Sets per muscle are counted by one rule, `MuscleVolume` (Overlo4dCore): ticked sets only, no warm-ups or cardio, secondary muscles count half.
- Exercise screen muscle view (`MuscleTargetsCard`, `Exercises/MuscleBodyView`): front and back pictures of the demo's 3D body from `Resources/MuscleBody` (grey base, one tint mask per muscle, a label grid for taps; read with `Overlo4dCore/MuscleBody`), male or female per `exerciseDemo.body`. `scripts/muscle_body.py` renders them (numpy + Pillow, after `fetch.sh`); rerun it when the pinned 3D data changes and fix its hand corrections. Every other muscle view uses `AnatomyFigure`.
- Demos: 3D only (`Exercises/ExerciseDemoViews`, `Demo3DViews` + `FormInspectionPanel`, state in `Overlo4dCore/FormInspection`; body setting `exerciseDemo.body`; licences in Settings › About). Custom exercises and built-ins without a clip have no demo. The drawn figure, the Free Exercise DB photos and Workout API were removed in 0.30 at the user's request; don't bring them back.
- Custom exercises via `ExerciseEditor` (muscles picked by tapping the figure).
- Built-ins have a `libraryKey` (lowercased first name), the identity that is the same on every phone; `id` differs per install. **When renaming a built-in, set `libraryKey` to its old name** (`Overlo4dCore/ExerciseMerge`), so history stays attached.
- Built-in library: the hand-written list in `Gym/ExerciseLibrary.swift` plus 550 from talktofit-3d-exercises (MIT), generated into `Overlo4dCore/Demo3DCatalog` (which also maps exercise name → 3D clip id) by `python3 -I scripts/exercises3d/catalog.py Resources/Exercise3D/catalog.json` (run `fetch.sh` first). To fix a generated exercise, change the script's tables and rerun. Stretches and mobility drills list their muscles as tertiary so they add no weekly sets.
- Our own 3D movements: `scripts/exercises3d/own/movements.py`, written for talktofit's generator (`motions/`, MIT). `own/build.sh` rebuilds the committed clips in `own/data` (needs numpy); `fetch.sh` adds them to the download. A new exercise is a few lines there, mostly a copy of a similar one with changes; look at it in talktofit's web page (`sheet.html`) before shipping, both bodies and the mistake views.

**Daily summary** (`Overlo4dCore/DailyMetrics`): one row per day (training, cardio, food, water, sleep, weight), nil where nothing was recorded. Use it for anything that compares or charts days.

**Health page** (`Dashboard/HealthPage`, Progress › Health; Overlo4dCore `Dashboard`): one card per `DashboardMetric` over 7/30/90 days against the stretch before, built on `DailyMetrics`; steps and active energy come from `HealthManager.activity(days:)`. Order and hidden cards in `dashboard.layout`. Charts use `Views/TrendChart`, empty states `Views/EmptyState`.

**Goals and reports**: lift goals (`LiftGoal` in `gym.json`, `Views/LiftGoalViews`), monthly report and food in the weekly recap (Overlo4dCore `PeriodReport`, `Views/MonthlyReportViews`), sets per muscle over time (`MuscleTrendCard`), stand-ins on Replace exercise (`ExerciseSubstitutes`).

**Food** (`Food/*`; Overlo4dCore `FoodDiary`, `Nutrition*`, `Fasting`, `CommonFoods`, `OpenFoodFacts`, `OnlineFoodSources`): Lifesum-style diary, calorie/macro goals from body+activity, barcode scan (`BarcodeScanner`), search Open Food Facts (no key), USDA FoodData Central and Spoonacular recipes (user's free keys), offline common foods (`CommonFoodsData.swift`, generated from USDA SR Legacy by `python3 -I scripts/foods/catalog.py <csv folder>`; edit the script's list, never the Swift file; ids are saved in food logs, so never change one), water, fasting timer, nutrition rating, weight log. Own recipes (`HomeRecipe`, `Food/FoodItemsEditor`) and saved meals are in `food.json`. Training days can have their own calories (`trainingKcal`); `dayGoals` keeps the goal each past day had, so read a day's goal with `goal(for:)`, not `goal`. `FoodStore.diary` fills in the training days.

**Sleep** (`Sleep/*`; Overlo4dCore `Sleep`, `SleepInsights`, `SleepLinks`): Health stages + manual logging, sleep score, wind-down/bedtime reminders, caffeine cutoff, "Good night" buttons, tags linked to workouts/food.

**Body** (`Body/*`; Overlo4dCore `Body`): measurements (body fat and waist also read from Health), progress photos front/side/back, side-by-side and slider compare. The backup copies photos beside its JSON file only when "Include progress photos" is on (`PhotoBackup`, off by default).

**Health** (`Health/*`): HealthKit read (steps, energy, exercise minutes, sleep, weight, body fat, waist, workouts) and write (finished workouts); imports other apps' / Watch workouts, merges overlapping sessions (`Overlo4dCore/Overlap`, `HealthLinking`). Health access is re-granted on a new phone. Health treats samples from the old bundle ID (xtool build) as another app's, so copies are recognised by ID (`HealthLinking.isCopy`, food record IDs).

**Peptides** (`Peptides/*`; Overlo4dCore `Peptides`): private tracker opened only from Settings › Private (full-screen cover, Hide button closes it and Settings). `Reconstitution` maths for U-100 syringes (mg/mL = vial mg ÷ water mL; mcg per unit = mcg/mL ÷ 100; units = target mcg ÷ mcg per unit, rounded to the nearest 1 or 0.5 unit mark), `SyringeGauge` (Canvas), schedules, site rotation, vial countdown; `PeptideInsights` (Overlo4dCore): cycles (weeks on/off, nothing due when off), adherence, reminder dates, `PeptideTrainingSummary` (workouts/week and body weight since a start day vs the time before), mixed-vial age, spare vials; per-entry custom draw and feeling 1–5. The tracker gets workouts and weights as a plain `PeptideTrainingContext` snapshot when it opens (one-way). `PeptideReminders` schedules generic "You have a reminder." notifications (ids `pep.N`), refreshed on change and when the app backgrounds; no PIN (removed at the user's request), the screen only blanks in the app switcher. Ships no suggested amounts; keep it that way and keep it isolated from the rest of the app.

**Tools and extras**: `Tools/` plate calculator, 1RM calculator, stopwatch/countdown/intervals/EMOM; `QuickCount/` rep counter (Outdoor Office style, shared with the Reps widget); `Share/` story-style share cards (PNG), export to CSV/text/JSON (`Overlo4dCore/Export`); `About/Changelog.swift`; Edit Home sheet (`HomeLayout`, hide/reorder cards); Home is `Views/HomeTab` (greeting, week card with weekly goal, tool tiles, Today and Training sections).

**Widgets** (`Overlo4dWidget/*`): Training, Food, Reps; small/medium/large + lock-screen accessory + StandBy; tint-safe colours (`WidgetColors`). They read App Group JSON snapshots written by the app; app reloads timelines on going to background. Training shows the weekly goal from `ActivitySnapshot.weeklyGoal` (rewritten when the goal changes).

**Backup** (`Backup/*`, `Overlo4dCore/Backup`): one JSON of all data files + settings written to a user-picked folder (iCloud Drive) via security-scoped bookmark; automatic when leaving the app if data changed; restore on a new phone. Progress photos go to `ProgressPhotos/` in that folder when switched on. Add any new data file to `BackupStore.documentFiles`.

## Integrations
| Service | Where | Notes |
|---|---|---|
| Open Food Facts | `Overlo4dCore/OpenFoodFacts` | barcode + search, no key |
| USDA FDC / Spoonacular | `Overlo4dCore/OnlineFoodSources` | user keys |
| Apple Health / HealthKit | `Health/*` | entitlement in `Support/Overlo4d.entitlements` |
| iCloud Drive folder | `Backup/*` | no iCloud entitlement |

## Testing
- iOS builds can be checked on the user's PC when it is connected (Desktop Commander, PowerShell): `git pull --ff-only origin main` in `C:\Users\mahmu\Desktop\GitRepo\Overlo4d`, then `wsl -d Ubuntu-24.04 --cd /mnt/c/Users/mahmu/Desktop/GitRepo/Overlo4d -- bash -lc "xtool dev build"` (builds without a phone; leave the untracked `graphify-out/` alone).
- Only **Overlo4dCore builds on Linux**. To compile the iOS targets, push to a `claude/**` branch: `.github/workflows/compile.yml` builds both variants (xtool package and `APP_STORE` project) on GitHub without signing or uploading. Do that before pushing app code to `main`. It doesn't run the app, so say what hasn't been tried on a phone. Compile errors the user reports from `xtool dev` are most likely in recently added app-layer code.
- Run: `cd Packages/Overlo4dCore && swift test` (swift-testing; ~264+ tests). CI does the same.
- Cloud container has no `swift` and github/download.swift.org are blocked. Pull the toolchain from Docker Hub's registry API without docker: token from `auth.docker.io` (scope `repository:library/swift:pull`), manifest list for `library/swift:6.1-noble` → amd64 manifest → the ~900 MB layer, `tar -xzf` into a scratch dir, put `usr/bin` on PATH, then `swift test --scratch-path <scratch>/build` (Swift 6.1.3). If rate-limited (TOOMANYREQUESTS) use `https://mirror.gcr.io/v2/library/swift/...` (no token, same paths). Re-read the manifest each time; digests change. Don't run this from several threads at once.
- Re-run only failing tests while fixing, then the full suite once.
- README mockups are HTML rendered with Playwright: `scripts/mockups/render.js` (screens.html, widgets.html, muscle-gifs.js). Screenshots in README/docs are mockups, not simulator captures. Project files copies go under `/mnt/project-files/<topic>/`.

## Conventions
- **Motion** (`Views/Motion.swift`): use `Motion.tap` (presses, ticks), `.standard` (content changing in place), `.arrive` (things that appear), via `Motion.animate {}` which fades instead under Reduce Motion; transitions `.rise(reduceMotion:)`/`.pop(reduceMotion:)`; `.reveal(isShown, delay:)` for staggered entrances; `.buttonStyle(.pressable)` for tappable cards. No zoom navigation transitions: in 0.13 a workout zoomed open from Home (whose nav bar is hidden) had no way back, so pushes use the standard slide. No repeating SwiftUI animations (use symbol effects); keep frequent interactions instant.
- **Haptics**: `.sensoryFeedback` at the call site: `.selection` for picking or nudging a value, `.setDone` (success) for a ticked set, `.workoutDone` (heavy impact) for a saved workout, `.success` for other completions; the rest end plays a notification haptic from `RestTimer`.
- **UI**: `.card()` (white, radius 22, faint edge, soft shadow), `Theme.fill` for wells/badges, `.eyebrow()` for small sentence-case labels, headings Schibsted Grotesk bold in sentence case (`Typo.title`, `.display()` renders Grotesk). **Big Shoulders condensed only for numbers** (`Typo.display`). No all-caps headings, no ticket/bib styling. Colours via `Theme`/`Accent` tokens (light + dark), never hard-coded.
- User-facing copy says "Overlo4d". Plain, short sentences.
- Every release: bump version in **both** `Support/Overlo4d-Info.plist` and `Support/Overlo4dWidget-Info.plist` (version + build) and add a `Changelog.entries` item at the top (`About/Changelog.swift`). Currently 0.38 / 38.
- New data file → add to `BackupStore.documentFiles`; new user setting → add to `BackupStore.settingsKeys`; new widget-visible data → App Group file via `SharedStorage`.
- Pure logic + tests in Overlo4dCore first, then wire UI. Keep structs `Sendable`; mind Swift 6 strict concurrency (stores are `@MainActor`).
- Don't add dependencies. Don't commit keys or tokens.
- Known gaps / ideas: body weight kg only, no watchOS app, no interactive widget buttons (xtool), progress photos only in the backup when switched on.

## Git rules (the user's standing rules)
- **Commit straight to `main`. No branches, no PRs.** Always `git pull --rebase origin main` first: other Claude threads commit to main concurrently (e.g. muscle GIFs, new features).
- Commit messages are 1 to 5 lines. **No** Claude Code, Co-Authored-By or session attribution lines, no model names.
- Push with `git push origin main`; retry network errors with backoff.
- Pushes to main on GitHub trigger the Overlo4dCore CI.

## Working with the user
mahmud is on a Windows PC only (no Mac). They can't see cloud-container output, so deliver previews as images/files in `/mnt/project-files/`. Verify claims before stating them; say plainly when app-layer code is uncompiled. Release notes the user reads are the `Changelog` entries.

## Added in 0.12 (app layer uncompiled, Overlo4dCore tested)
- **Units**: `Units.weight` (kg/lb, key `units.weight` in the App Group defaults, `SharedUnit` for widgets). Weights are always stored in kg. Show them with `Fmt.load` / `Fmt.mass` / `Fmt.volume`; `Fmt.weight` is a plain number formatter. Body weight is still kg only.
- **Cardio**: `CardioSession` (Overlo4dCore) in `gym.json` under `cardio`; `Views/CardioViews.swift`; saved to Health by `HealthManager.save(_: CardioSession)`.
- **Deload**: `Deload.assess` + `GymStore.deloadAdvice/startDeload` (`deload.start`; `deload.end` when stopped early; program days are never lightened, and lightened sessions are left out of progression and forecast), `DeloadCard` on Home. **Forecast**: `StrengthForecast`, `ForecastCard` on the exercise screen. **Weekly report**: `WeeklyReport.build`, `CoachReportCard` in the recap.
- **Reminders**: see Notifications under Added in 0.35.
- **Import**: `WorkoutImport` (Strong, Hevy, own CSV), `Share/ImportSheet.swift`, `GymStore.importWorkouts`.
- **Links**: `AppLink` parses every `overlo4d://` (and old `tally://`) link (widgets, Home Screen menu in Info.plist, Shortcuts "Open URLs"). App Intents are not used: xtool doesn't generate their metadata.
- **Shortcuts actions (0.14)**: `overlo4d://water?glasses=|ml=`, `weight?kg=|lb=`, `reps?add=&exercise=`, `rest?seconds=` log straight away (`RootView.open` returns a `LinkOutcome`, shown as a `LinkNote` capsule); `AppLinkRequest` reads `x-success`/`x-error` (also the `overlo4d://x-callback-url/<action>` form) so Shortcuts' Open X-Callback URL resumes with `result`/`errorMessage`. Links are listed in Settings › Siri and Shortcuts (`ShortcutsSettingsSection`). Real App Intents would need xtool's draft PR #397 (parameterless intents only), not in a release as of v1.24.0.

## Added in 0.35
- **Notifications**: `Overlo4dCore/NotificationPlan` (`NotificationPlanner`, pure and tested) decides every pending reminder; `Notifications/ReminderScheduler` replaces them when the app is opened or left and when a setting changes; `NotificationDelegate` handles taps (via `LinkInbox`) and the Log a glass / Snooze buttons. New choices are `ReminderPreferences` (UserDefaults `reminders.preferences`); older keys and `food.json`'s `remindsMeals` still hold their switches. Timers, the fast and peptide reminders schedule their own. Ask for permission only when a reminder is switched on.
- **Link actions**: `Gym/QuickActions` does the logging links, for URLs, notification buttons and intents.
- **Widgets**: Today, Recovery, Sleep, Dashboard, Milestones and Water read `day.json` (`Overlo4dKit/DaySnapshot`, written by `Gym/DaySnapshotWriter`) plus the older snapshots.
- **Siri, widget button, controls** (store build): `Sources/Overlo4dIntents/QuickIntents` hands an `overlo4d://` link to the app; `LiveActivityIntent` makes it run in the app's process. Phrases in `Gym/AppShortcuts`, controls in `Overlo4dWidget/Controls`.
- **Apple Watch** (store build, `project.yml` only): `Sources/Overlo4dWatch` and `Overlo4dWatchWidget`; phone side `Watch/PhoneWatchBridge`; shared values and set logic in `Overlo4dCore/WatchLink`. The phone owns the data: it sends plans, the Watch sends back finished workouts, matched by ID so a repeat adds nothing. A workout running on the phone is not mirrored to the Watch.
- **Calendar**: `Notifications/CalendarButtons` uses the system event editor, so there is no calendar permission.

## Added in 0.38
- **Sharing plans and programs**: `Overlo4dCore/RoutineShare` (the format; validates and clamps everything it reads, matches exercises by `libraryKey` then name) and `Share/RoutineSharing` (QR as `overlo4d://import?d=`, `.overlo4dplan` files, declared in Info.plist). Loads and notes are left out unless switched on. Importing only adds, never replaces.
- **Past programs**: finished, or `StrengthProgram.endedAt` set. **Muscle set targets**: `GymData.muscleTargets`. **Planned deload**: `GymStore.deloadPlanned` (`deload.planned`); read the start through `currentDeloadStart`.
- **Habit milestones** use `gym.milestoneStats(food:sleep:)`. **Favourite foods**: `FoodDiary.favorites`.

## Accounts and sync (off until a server exists)
- Store build only (`#if APP_STORE`, `Sources/Overlo4d/Cloud/`). `CloudConfig.server == nil` hides it and nothing is sent. Setup and the privacy changes that must ship with switching it on: `supabase/README.md`.
- Logic is in Overlo4dCore (`SyncData`, `SyncEngine`, `CloudClient`, `RecoveryCode`, `SealedSyncCipher`). Records are cut from the data files and encrypted on the phone; the server can't read them. Progress photos and peptides don't sync.
- **`SyncSchema` describes every synced file.** A new list or map in a data file must be added there, or it is sent as one block; bump `SyncSchema.version` when a record's shape changes so older apps hold it.
- CryptoKit tests only run on the Mac job in `compile.yml`.

