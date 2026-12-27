#!/usr/bin/env python3
"""Writes the exercise library that comes from talktofit's 3D catalog.

    python3 -I scripts/exercise_catalog.py <talktofit data folder>

Outputs (both generated, don't edit by hand):
- Sources/Overlo4d/Gym/ExerciseLibrary+Catalog.swift: catalog exercises the library didn't have.
- Packages/Overlo4dCore/Sources/Overlo4dCore/ExerciseClips.swift: exercise name -> 3D clip id.

Built-in names never change here: saved workouts are matched to the library by name.
"""
import json
import re
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP_OUT = ROOT / "Sources/Overlo4d/Gym/ExerciseLibrary+Catalog.swift"
CORE_OUT = ROOT / "Packages/Overlo4dCore/Sources/Overlo4dCore/ExerciseClips.swift"

# Built-in exercises that are the same movement as a catalog one, so it isn't added again.
SAME = {
    "Bench Press (Barbell)": "barbell-bench-press",
    "Incline Bench Press (Barbell)": "barbell-incline-bench-press",
    "Decline Bench Press (Barbell)": "decline-barbell-bench-press",
    "Bench Press (Dumbbell)": "dumbbell-bench-press",
    "Incline Bench Press (Dumbbell)": "dumbbell-incline-bench-press",
    "Bench Press (Smith Machine)": "smith-machine-bench-press",
    "Incline Bench Press (Smith Machine)": "smith-machine-incline-bench-press",
    "Chest Press (Machine)": "machine-chest-press",
    "Incline Chest Press (Machine)": "incline-machine-chest-press",
    "Chest Fly (Machine)": "machine-pec-fly",
    "Chest Fly (Dumbbell)": "dumbbell-chest-fly",
    "Chest Fly (Cable)": "cable-pec-fly",
    "Cable Crossover": "cable-high-to-low-fly",
    "Push-ups": "push-up",
    "Dips": "parallel-bar-dips",
    "Deadlift (Barbell)": "barbell-deadlift",
    "Pull-ups": "pull-ups",
    "Chin-ups": "chin-ups",
    "Pull-ups (Weighted)": "weighted-pull-ups",
    "Assisted Pull-up (Machine)": "machine-assisted-pull-up",
    "Lat Pulldown (Cable)": "lat-pulldown",
    "Close Grip Lat Pulldown (Cable)": "narrow-pulldown",
    "Lat Pulldown (Machine)": "machine-pulldown",
    "Straight Arm Pulldown (Cable)": "straight-arm-lat-pulldown",
    "Bent Over Row (Barbell)": "barbell-bent-over-row",
    "Pendlay Row (Barbell)": "pendlay-row",
    "T-Bar Row": "landmine-t-bar-rows",
    "Seated Row (Cable)": "machine-seated-cable-row",
    "Seated Row (Machine)": "machine-neutral-row",
    "Iso-Lateral Row (Machine)": "hammer-strength-iso-lateral-row",
    "Dumbbell Row": "dumbbell-single-arm-row",
    "Chest Supported Row (Dumbbell)": "chest-supported-dumbbell-row",
    "Inverted Row": "inverted-row",
    "Back Extension": "back-extension",
    "Shrug (Barbell)": "barbell-shrug",
    "Shrug (Dumbbell)": "dumbbell-shrug",
    "Overhead Press (Barbell)": "barbell-overhead-press",
    "Shoulder Press (Dumbbell)": "dumbbell-seated-overhead-press",
    "Shoulder Press (Machine)": "selectorized-overhead-press-machine",
    "Shoulder Press (Smith Machine)": "smith-machine-seated-overhead-press",
    "Arnold Press (Dumbbell)": "arnold-press",
    "Lateral Raise (Dumbbell)": "dumbbell-lateral-raise",
    "Lateral Raise (Cable)": "cable-low-single-arm-lateral-raise",
    "Lateral Raise (Machine)": "machine-lateral-raise",
    "Front Raise (Dumbbell)": "dumbbell-front-raise",
    "Upright Row (Barbell)": "barbell-upright-row",
    "Face Pull (Cable)": "cable-rope-face-pulls",
    "Rear Delt Fly (Dumbbell)": "dumbbell-rear-delt-fly",
    "Rear Delt Fly (Cable)": "cable-crossover-rear-delt-fly",
    "Rear Delt Fly (Machine)": "reverse-pec-deck",
    "Bicep Curl (Barbell)": "barbell-curl",
    "Bicep Curl (Dumbbell)": "dumbbell-curl",
    "Bicep Curl (Cable)": "cable-bar-curl",
    "Hammer Curl (Dumbbell)": "dumbbell-hammer-curl",
    "Hammer Curl (Cable)": "cable-rope-hammer-curl",
    "Preacher Curl": "ez-bar-preacher-curl",
    "Preacher Curl (Machine)": "machine-preacher-curl",
    "Incline Curl (Dumbbell)": "dumbbell-incline-curl",
    "Concentration Curl (Dumbbell)": "dumbbell-concentration-curl",
    "Triceps Pushdown (Cable)": "cable-bar-pushdown",
    "Rope Pushdown (Cable)": "cable-rope-pushdown",
    "Overhead Triceps Extension (Cable)": "cable-rope-overhead-tricep-extension",
    "Overhead Triceps Extension (Dumbbell)": "dumbbell-seated-overhead-tricep-extension",
    "Triceps Extension (Machine)": "machine-tricep-extension",
    "Seated Dip (Machine)": "machine-dips",
    "Skull Crusher (Barbell)": "barbell-skullcrusher",
    "Skull Crusher (Dumbbell)": "dumbbell-skullcrusher",
    "Triceps Kickback (Dumbbell)": "dumbbell-tricep-kickback",
    "Close Grip Bench Press": "barbell-close-grip-bench-press",
    "Bench Dips": "bench-dips",
    "Squat (Barbell)": "barbell-squat",
    "Front Squat (Barbell)": "front-squat",
    "Squat (Smith Machine)": "smith-machine-squat",
    "Hack Squat (Machine)": "machine-hack-squat",
    "Pendulum Squat (Machine)": "pendulum-squat-v-squat",
    "Goblet Squat": "dumbbell-goblet-squat",
    "Leg Press": "machine-leg-press",
    "Romanian Deadlift (Barbell)": "barbell-romanian-deadlift",
    "Good Morning (Barbell)": "good-mornings",
    "Bulgarian Split Squat": "dumbbell-bulgarian-split-squat",
    "Lunge (Dumbbell)": "dumbbell-alternating-forward-lunge",
    "Step-up (Dumbbell)": "dumbbell-step-up-high",
    "Leg Extension (Machine)": "machine-leg-extension",
    "Leg Curl (Machine)": "lying-leg-curl",
    "Seated Leg Curl (Machine)": "seated-leg-curl",
    "Hip Adduction (Machine)": "machine-hip-adduction",
    "Calf Raise": "standing-calf-raise-machine",
    "Seated Calf Raise (Machine)": "machine-seated-calf-raise",
    "Squats": "bodyweight-squat",
    "Wall Sit": "wall-sit",
    "Hip Thrust (Barbell)": "barbell-hip-thrust",
    "Hip Thrust (Machine)": "machine-hip-thrust",
    "Hip Abduction (Machine)": "machine-hip-abduction",
    "Glute Kickback (Cable)": "cable-kickback",
    "Glute Kickback (Machine)": "glute-kickback-machine",
    "Glute Bridge": "glute-bridge",
    "Plank": "front-plank-on-elbows",
    "Side Plank": "elbow-side-plank",
    "Crunch": "crunches",
    "Crunch (Machine)": "machine-crunch",
    "Cable Crunch": "kneeling-cable-crunch",
    "Sit-ups": "sit-up",
    "Hanging Leg Raise": "hanging-leg-raise",
    "Lying Leg Raise": "lying-straight-leg-raise",
    "Russian Twist": "bodyweight-russian-twist",
    "Dead Bug": "dead-bug",
    "Woodchopper (Cable)": "cable-wood-chopper",
    "Pallof Press (Cable)": "cable-pallof-press",
    "Rowing Machine": "steady-state-rowing-machine",
    "Elliptical": "elliptical",
    "Stair Climber": "stair-climber",
    "Jump Rope": "jump-rope",
    "Burpees": "burpee",
    "Mountain Climbers": "mountain-climber",
    "Kettlebell Swing": "kettlebell-swing",
    "Power Clean (Barbell)": "power-clean-no-overhead-press",
    "Thruster (Barbell)": "barbell-thruster",
    "Farmer's Walk": "dumbbell-farmer-carry",
}

# Built-ins that show a close relative's clip. The relative stays a separate exercise.
BORROWED = {
    "Dips (Weighted)": "parallel-bar-dips",
    "Chin-ups (Weighted)": "chin-ups",
    "Romanian Deadlift (Dumbbell)": "dumbbell-stiff-leg-deadlift",
    "Bicep Curl (EZ Bar)": "barbell-curl",
    "Reverse Curl (EZ Bar)": "reverse-grip-barbell-curl",
    "Running": "long-run",
    "Walking": "incline-treadmill-walk",
    "Cycling": "steady-state-ride",
}

# Catalog entries that only repeat a built-in under another name.
REPEATS = {"barbell-bent-over-row-overhand", "dumbbell-row-unilateral"}

# Names the "Barbell Curl" -> "Curl (Barbell)" rule would get wrong.
NAMES = {
    "bulgarian-split-squat": "Bulgarian Split Squat (Bodyweight)",
    "dumbbell-front-squat-tempo": "Front Squat, Tempo (Dumbbell)",
    "dumbbell-step-up-low": "Step-up, Low (Dumbbell)",
    "kettlebell-row-single": "Row, Single (Kettlebell)",
    "machine-cable-v-bar-push-downs": "V-Bar Pushdown (Cable)",
}

PREFIXES = [
    ("Smith Machine ", "Smith Machine"),
    ("Barbell ", "Barbell"),
    ("Dumbbell ", "Dumbbell"),
    ("Kettlebell ", "Kettlebell"),
    ("EZ Bar ", "EZ Bar"),
    ("Cable ", "Cable"),
    ("Machine ", "Machine"),
    ("Banded ", "Band"),
    ("Band ", "Band"),
]

# First match wins, so "Smith Machine" is read before "Machine".
NAMED_EQUIPMENT = [
    (r"suspension", "other"),
    (r"smith", "smith"),
    (r"ez bar", "ezBar"),
    (r"dumbbell", "dumbbell"),
    (r"kettlebell", "kettlebell"),
    (r"trap bar|barbell", "barbell"),
    (r"cable", "cable"),
    (r"\bband(ed)?\b", "band"),
    (r"machine|lever|hammer strength|selectorized|pec deck|assault bike|elliptical|arc trainer|"
     r"stair climber|versaclimber|ski erg|spin bike|rowing", "machine"),
]
EQUIPMENT_OVERRIDES = {
    "belt-squat": "machine",
    "single-leg-press": "machine",
    "reverse-hack-squat": "machine",
    "landmine-press": "barbell",
    "single-arm-landmine-press": "barbell",
    "single-arm-landmine-row": "barbell",
    "meadows-row": "barbell",
    "landmine-t-bar-rows": "barbell",
    "chest-supported-t-bar-row": "barbell",
    "pallof-press": "band",
    "battle-ropes": "other",
    "sled-push-pull": "other",
    "sled-pull": "other",
    "wrist-roller": "other",
    "wall-ball": "other",
    "medicine-ball-throw": "other",
    "walking-lunge-with-twist": "other",
}

MUSCLES = {
    "Chest": "chest", "Front Delts": "frontDelts", "Side Delts": "sideDelts", "Rear Delts": "rearDelts",
    "Biceps": "biceps", "Triceps": "triceps", "Forearms": "forearms", "Core": "abs", "Obliques": "obliques",
    "Traps": "traps", "Upper Back": "upperBack", "Lats": "lats", "Lower Back": "lowerBack",
    "Glutes": "glutes", "Quads": "quads", "Hamstrings": "hamstrings", "Adductors": "adductors",
    "Calves": "calves",
    # The app's figure has no region for these, so the nearest one stands in. Hip flexors are dropped.
    "Abductors": "glutes", "Tibialis": "calves", "Neck": "traps",
}
MUSCLE_GROUP = {
    "chest": "chest", "frontDelts": "shoulders", "sideDelts": "shoulders", "rearDelts": "shoulders",
    "biceps": "biceps", "forearms": "biceps", "triceps": "triceps", "traps": "back", "upperBack": "back",
    "lats": "back", "lowerBack": "back", "glutes": "glutes", "quads": "legs", "hamstrings": "legs",
    "adductors": "legs", "calves": "legs", "abs": "core", "obliques": "core",
}
# Shares of the hardest working muscle (1.0) from which a muscle counts as primary or secondary.
PRIMARY_SHARE = 0.8
SECONDARY_SHARE = 0.45

# Neck work is strength training, unlike the rest of the mobility set.
NECK_STRENGTH = {"neck-curl", "neck-extension"}


def clip_header(data, clip_id):
    blob = (data / "clips" / f"{clip_id}-male.bin").read_bytes()
    end = struct.unpack_from("<I", blob, 4)[0]
    return json.loads(blob[8:end])


def display_name(entry):
    if entry["id"] in NAMES:
        return NAMES[entry["id"]]
    name = entry["name"].replace(" - ", ", ")
    for prefix, label in PREFIXES:
        if name.startswith(prefix):
            return f"{name[len(prefix):]} ({label})"
    return name


def equipment(entry, header):
    clip_id, name = entry["id"], entry["name"].lower()
    if clip_id in EQUIPMENT_OVERRIDES:
        return EQUIPMENT_OVERRIDES[clip_id]
    for pattern, value in NAMED_EQUIPMENT:
        if re.search(pattern, name):
            return value
    # The name doesn't say, so look at what the figure holds or stands in.
    prop = header.get("prop") or ""
    machines = [piece[0] for piece in header.get("pieces") or [] if "bench" not in piece[0]]
    if "pulldown" in name:
        return "cable"
    if prop.startswith(("bar", "trapbar")):
        return "barbell"
    if "dumbbell" in prop:
        return "dumbbell"
    if "kettlebell" in prop:
        return "kettlebell"
    if prop.startswith(("backpack", "plate", "pinch", "medball")):
        return "other"
    if any("cable" in piece for piece in machines):
        return "cable"
    if machines:
        return "machine"
    return "bodyweight"


def kind(entry, gear):
    name, motion_set = entry["name"].lower(), entry["set"]
    if motion_set == "r_cardio":
        if re.search(r"\brun|running (intervals|cooldown)|walk|hik|ride|cycling|bike|row|swim|stroke|ski|"
                     r"hill climb|lunge sprint", name) and "high knees" not in name:
            return "distanceDuration"
        return "repsOnly" if "bound" in name else "duration"
    if re.search(r"plank|hold|stretch|carry|balance|wall sit|dead hang|towel hang|pinch|isometric", name):
        return "duration"
    if re.search(r"\bweighted\b", name) and gear in ("bodyweight", "other"):
        return "weightedBodyweight"
    if gear in ("bodyweight", "band") or "suspension" in name:
        return "repsOnly"
    return "weightReps"


def muscles(entry):
    """(primary, secondary, tertiary), each in the catalog's order."""
    name = entry["name"].lower()
    shares = {}
    for muscle in entry["muscles"]:
        key = MUSCLES.get(muscle["name"])
        if muscle["name"] == "Core" and re.search(r"twist|side|chop|pallof|windmill|rotation", name):
            key = "obliques"
        if key:
            shares[key] = max(shares.get(key, 0), muscle["share"])
    if not shares:
        shares = {"quads": 1.0}  # only hip flexors listed
    top = max(shares.values())
    primary = [m for m, s in shares.items() if s >= min(PRIMARY_SHARE, top)]
    secondary = [m for m, s in shares.items() if m not in primary and s >= SECONDARY_SHARE]
    tertiary = [m for m, s in shares.items() if m not in primary and m not in secondary]
    return primary, secondary, tertiary


def is_stretch(entry):
    """Mobility drills and tests. Their muscles are listed as stabilisers, so they add no weekly sets."""
    return entry["set"] == "q_mobility" and entry["id"] not in NECK_STRENGTH


def group(entry, primary):
    motion_set, name = entry["set"], entry["name"].lower()
    if motion_set == "r_cardio":
        return "cardio"
    if is_stretch(entry):
        return "other"
    if motion_set == "n_power" or re.search(r"carry|thruster", name):
        return "fullBody"
    if "bench press" in name and "chest" in primary:
        return "chest"
    if motion_set in ("a_squat", "b_lunge", "c_legs"):
        return "legs"
    if "deadlift" in name and not re.search(r"romanian|stiff", name):
        return "back"
    return MUSCLE_GROUP[primary[0]]


def grip(name):
    if re.search(r"reverse.grip|underhand|chin.up|supinating", name):
        return "underhand"
    if re.search(r"neutral|hammer (curl|preacher)|rope", name):
        return "neutral"
    return "overhand" if "overhand" in name else None


def force(name, exercise_kind):
    if exercise_kind == "duration" and re.search(r"plank|hold|carry|hang|wall sit|pinch|isometric", name):
        return "hold"
    if re.search(r"\brow|pull|curl|deadlift|shrug|\bchin|back extension|hyperextension", name):
        return "pull"
    if re.search(r"press|push|squat|lunge|extension|dip|thrust|step.up", name):
        return "push"
    return None


def swift_list(values):
    return "[" + ", ".join(f".{v}" for v in values) + "]"


def definition(entry, data):
    name = display_name(entry)
    lower = entry["name"].lower()
    gear = equipment(entry, clip_header(data, entry["id"]))
    exercise_kind = kind(entry, gear)
    primary, secondary, tertiary = muscles(entry)
    muscle_group = group(entry, primary)
    if is_stretch(entry):
        primary, secondary, tertiary = [], [], primary + secondary + tertiary
    if muscle_group == "cardio" and gear == "bodyweight":
        gear = None

    args = [f'"{name}"', f".{muscle_group}", f".{gear}" if gear else "nil", swift_list(primary)]
    if secondary:
        args.append(swift_list(secondary))
    if exercise_kind != "weightReps":
        args.append(f"kind: .{exercise_kind}")
    if tertiary:
        args.append(f"tertiary: {swift_list(tertiary)}")
    if grip(lower):
        args.append(f"grip: .{grip(lower)}")
    if not is_stretch(entry) and force(lower, exercise_kind):
        args.append(f"force: .{force(lower, exercise_kind)}")
    return muscle_group, name, f"        e({', '.join(args)}),"


def main(data):
    catalog = json.loads((data / "catalog.json").read_text())
    by_id = {entry["id"]: entry for entry in catalog}
    unknown = (set(SAME.values()) | set(BORROWED.values()) | REPEATS | set(NAMES)) - set(by_id)
    if unknown:
        sys.exit(f"not in the catalog: {sorted(unknown)}")
    for entry in catalog:
        if not re.fullmatch(r"[a-z0-9-]+", entry["id"]) or re.search(r'["\\\n]', entry["name"]):
            sys.exit(f"unsafe id or name: {entry['id']!r}")

    skipped = set(SAME.values()) | REPEATS
    added = [definition(entry, data) for entry in catalog if entry["id"] not in skipped]

    clips = dict(SAME) | BORROWED
    for entry in catalog:
        if entry["id"] not in skipped:
            clips[display_name(entry)] = entry["id"]
    library = (ROOT / "Sources/Overlo4d/Gym/ExerciseLibrary.swift").read_text()
    built_in = re.findall(r'^        e\("([^"]+)"', library, re.M)
    lowered = [n.lower() for n in built_in + [name for _, name, _ in added]]
    repeated = sorted({n for n in lowered if lowered.count(n) > 1})
    if repeated:
        sys.exit(f"duplicate names: {repeated}")
    missing = sorted((set(SAME) | set(BORROWED)) - set(built_in))
    if missing:
        sys.exit(f"not built-in exercises: {missing}")

    write_library(added)
    write_clips(clips)
    print(f"{len(catalog)} catalog entries: {len(added)} added, {len(skipped)} already built in")
    print("built-ins without a clip:", sorted(set(built_in) - set(clips)))


def write_library(added):
    groups = {}
    for muscle_group, _, line in added:
        groups.setdefault(muscle_group, []).append(line)
    lines = [
        "// Generated by scripts/exercise_catalog.py from talktofit-3d-exercises (MIT). Don't edit by hand.",
        "",
        "extension ExerciseLibrary {",
        "    /// Catalog exercises on top of the hand-written `defaults`.",
        "    /// One list per group keeps each array literal small enough to type-check quickly.",
        f"    static let catalog: [ExerciseDef] = {' + '.join(f'{g}Catalog' for g in groups)}",
    ]
    for muscle_group, entries in groups.items():
        lines += ["", f"    private static let {muscle_group}Catalog: [ExerciseDef] = [", *entries, "    ]"]
    APP_OUT.write_text("\n".join(lines + ["}", ""]))


def write_clips(clips):
    rows = [f'        "{name.lower()}": "{clip_id}",' for name, clip_id in sorted(clips.items(), key=lambda c: c[0].lower())]
    lines = [
        "// Generated by scripts/exercise_catalog.py from talktofit-3d-exercises (MIT). Don't edit by hand.",
        "",
        "/// Which 3D clip shows an exercise. Keyed by name, which is how saved exercises are matched to",
        "/// the library.",
        "public enum ExerciseClips {",
        "    /// The talktofit catalog id (`data/catalog.json`) for `name`, ignoring case.",
        "    public static func id(for name: String) -> String? {",
        "        byName[name.lowercased()]",
        "    }",
        "",
        "    static let byName: [String: String] = [",
        *rows,
        "    ]",
        "}",
        "",
    ]
    CORE_OUT.write_text("\n".join(lines))


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(Path(sys.argv[1]))
