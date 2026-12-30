#!/usr/bin/env python3
"""Writes Demo3DCatalog.swift from the talktofit-3d-exercises catalogue (MIT).

    python3 -I scripts/exercises3d/catalog.py <path to data/catalog.json>

The catalogue is read as data only. Every judgement call (which demo a built-in uses, which entries are
left out as duplicates, names, equipment, kinds) is in the tables below.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LIBRARY = ROOT / "Sources/Overlo4d/Gym/ExerciseLibrary.swift"
OUTPUT = ROOT / "Packages/Overlo4dCore/Sources/Overlo4dCore/Demo3DCatalog.swift"

# Built-in exercise -> catalogue id, checked by hand: same movement and same equipment only.
BUILT_IN = {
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
    "Dips (Weighted)": "parallel-bar-dips",
    "Deadlift (Barbell)": "barbell-deadlift",
    "Pull-ups": "pull-ups",
    "Chin-ups": "chin-ups",
    "Pull-ups (Weighted)": "weighted-pull-ups",
    "Chin-ups (Weighted)": "chin-ups",
    "Assisted Pull-up (Machine)": "machine-assisted-pull-up",
    "Lat Pulldown (Cable)": "lat-pulldown",
    "Close Grip Lat Pulldown (Cable)": "neutral-grip-lat-pulldown",
    "Lat Pulldown (Machine)": "machine-pulldown",
    "Straight Arm Pulldown (Cable)": "straight-arm-lat-pulldown",
    "Bent Over Row (Barbell)": "barbell-bent-over-row",
    "Pendlay Row (Barbell)": "pendlay-row",
    "T-Bar Row": "landmine-t-bar-rows",
    "Seated Row (Cable)": "machine-seated-cable-row",
    "Seated Row (Machine)": "machine-neutral-row",
    "Iso-Lateral Row (Machine)": "hammer-strength-iso-lateral-row",
    "Dumbbell Row": "dumbbell-row-unilateral",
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
    "Step-up (Dumbbell)": "dumbbell-step-up-low",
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
    "Running": "long-run",
    "Cycling": "steady-state-ride",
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

# Catalogue entries left out: the same exercise as a built-in or as another addition.
SKIP = {
    "barbell-bent-over-row-overhand",       # Bent Over Row (Barbell)
    "dumbbell-single-arm-row",              # Dumbbell Row
    "kettlebell-row-single",                # Single Arm Row (Kettlebell)
    "hamstring-curl",                       # Leg Curl (Machine)
    "machine-45-degree-back-extension",     # Back Extension
    "machine-45-degree-single-leg-press",   # Single Leg Press (Machine)
    "prying-goblet-squat",                  # Goblet Squat Prying Hold
    "standing-high-to-low-cable-chop",      # Woodchopper (Cable)
    "standing-cable-hip-abduction",         # Hip Abduction (Cable)
    "cable-overhead-tricep-press",          # Overhead Straight Bar Extension (Cable)
}

# Names that the automatic "Movement (Equipment)" rule would get wrong: id -> full name.
NAMES = {
    "reverse-grip-lat-pulldown": "Reverse Grip Lat Pulldown (Cable)",
    "standing-leg-curl": "Standing Leg Curl (Machine)",
    "single-leg-extension": "Single-Leg Extension (Machine)",
    "bodyweight-deadlift": "Bodyweight Deadlift",
    "bulgarian-split-squat": "Bulgarian Split Squat (Bodyweight)",
    "seated-calf-raise": "Seated Calf Raise (Dumbbell)",
    "barbell-banded-back-squat": "Banded Back Squat (Barbell)",
    "kettlebell-assisted-bulgarian-split-squat": "Assisted Bulgarian Split Squat (Kettlebell)",
    "dumbbell-front-squat-tempo": "Tempo Front Squat (Dumbbell)",
    "machine-goblet-sissy-squat": "Goblet Sissy Squat (Dumbbell)",
    "machine-horizontal-leg-press": "Horizontal Leg Press (Machine)",
    "single-leg-press": "Single Leg Press (Machine)",
    "calf-press": "Calf Press (Machine)",
    "machine-plate-loaded-leg-extension": "Plate Loaded Leg Extension (Machine)",
    "cable-single-leg-laying-leg-curl": "Single Leg Lying Leg Curl (Cable)",
    "lever-romanian-deadlift-plate-loaded": "Plate Loaded Romanian Deadlift (Machine)",
    "machine-back-extension": "Back Extension (Machine)",
    "standing-calf-raise-machine-shrug": "Calf Raise Machine Shrug",
    "lever-incline-single-arm-chest-press": "Single Arm Incline Chest Press (Machine)",
    "lever-lying-chest-press-plate-loaded": "Plate Loaded Lying Chest Press (Machine)",
    "standing-dumbbell-overhead-press": "Standing Overhead Press (Dumbbell)",
    "selectorized-torso-rotation-machine": "Torso Rotation (Machine)",
    "machine-plate-loaded-front-military-press": "Plate Loaded Military Press (Machine)",
    "machine-plate-loaded-t-bar-row": "Plate Loaded T-Bar Row (Machine)",
    "machine-cable-v-bar-push-downs": "V-Bar Pushdown (Cable)",
    "cable-overhead-straight-bar-extensions": "Overhead Straight Bar Extension (Cable)",
    "cable-row-bar-standing-row": "Standing Bar Row (Cable)",
    "dumbbell-row-bilateral": "Bent Over Row (Dumbbell)",
    "dumbbell-incline-row-elbows-in": "Incline Row, Elbows In (Dumbbell)",
    "eccentric-nordic-assisted": "Assisted Eccentric Nordic Curl",
    "indoor-cycling-spin-bike": "Spin Bike",
    "sled-push-pull": "Sled Push and Pull",
    "single-leg-barbell-squat-low-box": "Single-Leg Low Box Squat (Barbell)",
    "single-leg-dumbbell-romanian-deadlift-deficit": "Single-Leg Deficit Romanian Deadlift (Dumbbell)",
    "single-legged-romanian-deadlifts": "Single-Leg Romanian Deadlift",
    "hip-hinge-speed-romanian-deadlift": "Speed Romanian Deadlift (Barbell)",
    "pallof-press": "Pallof Press (Band)",
    "dead-bug-weighted": "Dead Bug (Dumbbell)",
    "arm-circles-front-back": "Arm Circles",
    "kettlebell-farmers-carry": "Farmer's Carry (Kettlebell)",
    "reverse-grip-tricep-pushdown": "Reverse-Grip Triceps Pushdown (Cable)",
}

# Equipment where the name has no equipment word, or the word misleads. Everything else without one is bodyweight.
EQUIPMENT = {
    "barbell": """safety-bar-squat pause-squat zercher-squat snatch-grip-deadlift deficit-deadlift sumo-deadlift good-mornings jm-press
        z-press spider-curl press-sit-up anti-gravity-press hip-hinge-speed-romanian-deadlift behind-the-neck-press bradford-press yates-row pendlay-row meadows-row
        single-arm-landmine-row landmine-t-bar-rows chest-supported-t-bar-row seal-row lying-cambered-barbell-row landmine-press single-arm-landmine-press overhead-hold-with-load
        front-raise-and-pullover hang-power-clean hang-clean push-jerk split-jerk hang-snatch snatch-pull
        snatch-grip-high-pull trap-bar-deadlift trap-bar-carry trap-bar-shrug""",
    "dumbbell": """machine-goblet-sissy-squat zottman-curl tate-press floor-press alternating-hammer-curl cross-body-hammer-curl seated-calf-raise
        lateral-raise-to-front-raise dead-bug-weighted incline-dumbbell-fly-with-twist single-arm-tricep-extension lying-single-arm-lateral-raise single-arm-incline-lateral-raise cuban-press
        devil-press man-maker""",
    "band": "pallof-press",
    "cable": """reverse-grip-lat-pulldown bayesian-curl cross-body-cable-tricep-extension single-arm-overhead-cable-extension lat-pulldown
        wide-grip-lat-pulldown narrow-pulldown neutral-grip-lat-pulldown single-arm-lat-pulldown
        straight-arm-lat-pulldown reverse-grip-tricep-pushdown straight-bar-bench-mid-row""",
    "machine": """standing-leg-curl single-leg-extension belt-squat calf-press reverse-hack-squat single-leg-press
        assault-bike arc-trainer versaclimber ski-erg
        indoor-cycling-spin-bike rowing-intervals rowing-sprint""",
    "other": """plate-forward-lunge plate-front-raise plate-pinch backpack-curls backpack-row wrist-roller
        walking-lunge-with-twist wall-ball medicine-ball-throw battle-ropes sled-push-pull sled-pull broomstick-pass-throughs
        controlled-forearm-pronation-supination""",
    None: """treadmill-run incline-treadmill-walk long-run tempo-run running-intervals running-cooldown
        hill-climb-repeats trail-run high-knees-running bounds hiking single-leg-bound lunge-sprint
        steady-state-ride cycling-warmup cycling-cooldown cycling-intervals cycling-sprint jump-rope
        shadow-boxing freestyle-swim swim-sprint-intervals swim-pull-drill swim-kick-drill backstroke-swim
        breaststroke-swim butterfly-swim""",
}
# First match wins, on the catalogue name.
EQUIPMENT_WORDS = [
    ("Suspension", "other"), ("Smith Machine", "smith"), ("EZ Bar", "ezBar"), ("Kettlebell", "kettlebell"),
    ("Dumbbell", "dumbbell"), ("Barbell", "barbell"), ("Cable", "cable"), ("Banded", "band"), ("Band", "band"),
    ("Hammer Strength", "machine"), ("Selectorized", "machine"), ("Lever", "machine"), ("Machine", "machine"),
    ("Bodyweight", "bodyweight"),
]
# The word that becomes the "(…)" suffix, and is taken out of the name.
SUFFIX = {
    "smith": ("Smith Machine", ["Smith Machine"]), "ezBar": ("EZ Bar", ["EZ Bar"]),
    "kettlebell": ("Kettlebell", ["Kettlebell"]), "dumbbell": ("Dumbbell", ["Dumbbell"]),
    "barbell": ("Barbell", ["Barbell"]), "cable": ("Cable", ["Cable"]), "band": ("Band", ["Band"]),
    "machine": ("Machine", ["Machine"]),
}

WEIGHTED = {"barbell", "dumbbell", "machine", "cable", "smith", "ezBar", "kettlebell"}
# Timed: holds, hangs, stretches, balance, carries, mobility drills and steady work without a distance.
DURATION = set("""split-squat-isometric-hold goblet-squat-prying-hold parallel-bar-support-hold dead-hang towel-hang
    towel-isometric-curls plate-pinch overhead-hold-with-load hollow-body-hold front-plank-on-elbows rkc-plank
    hand-plank body-saw elbow-side-plank dumbbell-side-plank copenhagen-plank l-sit-hold-parallel-bars
    dumbbell-farmer-carry kettlebell-farmers-carry trap-bar-carry dumbbell-suitcase-carry kettlebell-suitcase-carry
    suspension-high-plank suspension-side-plank suspension-body-saw suspension-chest-stretch
    suspension-hamstring-stretch suspension-half-kneeling-hip-flexor-stretch pilates-mermaid
    abdominals-stretch-variation-one abdominals-stretch-variation-two abdominals-stretch-variation-three
    abdominals-stretch-variation-four adductor-groin-stretch standing-wall-shoulder-opening-stretch
    spiderman-stretch worlds-greatest-stretch seated-wrist-extensor-stretch seated-wrist-flexor-stretch
    seated-lateral-neck-flexion-hold single-leg-balance elliptical arc-trainer stair-climber versaclimber jump-rope
    battle-ropes shadow-boxing high-knees-running swim-kick-drill swim-pull-drill""".split())
DISTANCE = set("""treadmill-run incline-treadmill-walk long-run tempo-run running-intervals running-cooldown
    hill-climb-repeats trail-run hiking indoor-cycling-spin-bike steady-state-ride cycling-warmup cycling-cooldown
    cycling-intervals cycling-sprint assault-bike steady-state-rowing-machine rowing-intervals rowing-sprint ski-erg
    sled-push-pull sled-pull freestyle-swim swim-sprint-intervals backstroke-swim breaststroke-swim
    butterfly-swim""".split())
KINDS = {
    "weighted-parallel-bar-straight-leg-raise": "weightedBodyweight",
    "dead-bug-weighted": "weightReps",
    # Holding a weight to push up from doesn't make its load something to log.
    "dumbbell-close-grip-push-up": "repsOnly",
    "plyometric-kettlebell-push-up": "repsOnly",
}

CARRIES = {"dumbbell-farmer-carry", "kettlebell-farmers-carry", "trap-bar-carry", "dumbbell-suitcase-carry",
           "kettlebell-suitcase-carry"}
GROUPS = {
    "dumbbell-suitcase-carry": "core", "kettlebell-suitcase-carry": "core",
    "seated-chin-tuck-neck-retraction": "other", "neck-curl": "other", "neck-extension": "other",
    "seated-lateral-neck-flexion-hold": "other",
    "barbell-box-squats": "legs", "reverse-hack-squat": "legs", "trap-bar-deadlift": "back",
    "barbell-thruster": "fullBody", "dumbbell-thruster": "fullBody", "kettlebell-thruster": "fullBody",
    "jump-squats": "legs", "vertical-jump": "legs", "box-jump": "legs", "broad-jump": "legs", "tuck-jump": "legs",
    "pogo-hops": "legs", "single-leg-hop": "legs", "timed-side-hop-test": "legs", "skater-bound": "legs",
    "snap-down-landing": "legs", "2-to-1-landing": "legs",
    "suspension-squat-row": "fullBody", "suspension-burpee": "fullBody", "bear-crawl": "fullBody",
    "copenhagen-plank": "core", "medicine-ball-throw": "chest", "jumping-jack": "cardio", "jump-rope": "cardio",
}

MUSCLES = {
    "Chest": "chest", "Front Delts": "frontDelts", "Side Delts": "sideDelts", "Rear Delts": "rearDelts",
    "Biceps": "biceps", "Triceps": "triceps", "Forearms": "forearms", "Core": "abs", "Obliques": "obliques",
    "Traps": "traps", "Upper Back": "upperBack", "Lats": "lats", "Lower Back": "lowerBack", "Glutes": "glutes",
    "Quads": "quads", "Hamstrings": "hamstrings", "Adductors": "adductors", "Calves": "calves",
    # The app has no muscle of its own for these.
    "Abductors": "glutes", "Tibialis": "calves", "Neck": "traps",
}
MUSCLE_GROUP = {
    "chest": "chest", "frontDelts": "shoulders", "sideDelts": "shoulders", "rearDelts": "shoulders",
    "biceps": "biceps", "forearms": "biceps", "triceps": "triceps", "abs": "core", "obliques": "core",
    "traps": "back", "upperBack": "back", "lats": "back", "lowerBack": "back", "glutes": "glutes",
    "quads": "legs", "hamstrings": "legs", "adductors": "legs", "calves": "legs",
}


# Mobility work outside the catalogue's mobility set.
DRILLS = {"suspension-chest-stretch", "suspension-hamstring-stretch", "suspension-half-kneeling-hip-flexor-stretch",
          "broomstick-pass-throughs", "band-shoulder-dislocates", "arm-circles-front-back"}
# In the mobility set but trained like any other lift.
STRENGTH = {"neck-curl", "neck-extension"}


def is_mobility(item):
    """Stretches and drills. Their muscles are listed as stabilisers, so they add no weekly sets."""
    return item["id"] in DRILLS or (item["set"] == "q_mobility" and item["id"] not in STRENGTH)


def words(text):
    return set(text.split())


def equipment_of(item):
    for equipment, ids in EQUIPMENT.items():
        if item["id"] in words(ids):
            return equipment
    for word, equipment in EQUIPMENT_WORDS:
        if re.search(rf"\b{word}\b", item["name"]):
            return equipment
    return "bodyweight"


def name_of(item, equipment):
    if item["id"] in NAMES:
        return NAMES[item["id"]]
    name = item["name"].replace("’", "'").replace(" - ", ", ")
    name = re.sub(r"\bPush[ -]Up(s?)\b", r"Push-up\1", name)
    name = re.sub(r"\bPull[ -]Up(s?)\b", r"Pull-up\1", name)
    name = re.sub(r"\bSit-?[Uu]p\b|\bSitup\b", "Sit-up", name)
    name = re.sub(r"\bStep[ -]Up\b", "Step-up", name)
    name = name.replace("Skullcrusher", "Skull Crusher")
    name = re.sub(r"\bTricep\b", "Triceps", name)
    suffix = None
    if equipment in SUFFIX:
        label, remove = SUFFIX[equipment]
        for word in remove:
            stripped = re.sub(rf"\s*\b{word}\b\s*", " ", name).strip()
            if stripped != name:
                name, suffix = stripped, label
                break
    elif equipment == "bodyweight":
        name = re.sub(r"\s*\bBodyweight\b\s*", " ", name).strip()
    # "Standing Calf Raise (Machine)" already carries its suffix.
    name = re.sub(r"\s*\(\)", "", name).strip()
    return f"{name} ({suffix})" if suffix else name


def muscles_of(item):
    shares = {}
    for muscle in item["muscles"]:
        # Hip flexors aren't on the app's figure; they only count (as quads) when nothing else leads.
        if muscle["name"] == "Hip Flexors":
            continue
        key = MUSCLES[muscle["name"]]
        shares[key] = max(shares.get(key, 0), muscle["share"])
    top = max(item["muscles"], key=lambda m: m["share"])
    if top["name"] == "Hip Flexors":
        shares["quads"] = 1.0
    ordered = sorted(shares.items(), key=lambda pair: -pair[1])
    primary = [m for i, (m, s) in enumerate(ordered) if i == 0 or s >= 0.75]
    secondary = [m for m, s in ordered if m not in primary and s >= 0.4]
    tertiary = [m for m, s in ordered if m not in primary and m not in secondary]
    return primary, secondary, tertiary


def is_uncounted(item):
    """Neck and shin work: the app has no such muscle, so it must not add sets to traps or calves."""
    return max(item["muscles"], key=lambda m: m["share"])["name"] in ("Neck", "Tibialis")


def kind_of(item, equipment):
    key = item["id"]
    if key in KINDS:
        return KINDS[key]
    if key in DURATION:
        return "duration"
    if key in DISTANCE:
        return "distanceDuration"
    return "weightReps" if equipment in WEIGHTED else "repsOnly"


def group_of(item, name, primary):
    key = item["id"]
    if key in GROUPS:
        return GROUPS[key]
    if key in DURATION and key in CARRIES:
        return "fullBody"
    if item["set"] == "r_cardio":
        return "cardio"
    if item["set"] == "n_power":
        return "fullBody"
    lower = name.lower()
    if "deadlift" in lower and not any(w in lower for w in ("romanian", "stiff")):
        return "back"
    group = MUSCLE_GROUP[primary[0]]
    if group == "glutes" and re.search(r"squat|lunge|step|deadlift", lower):
        return "legs"
    return group


def grip_of(name, equipment):
    lower = name.lower()
    if equipment in ("band", "other", None):
        return None
    if re.search(r"hammer(?! strength)|neutral", lower):
        return "neutral"
    if "curl" in lower:
        if "leg" in lower or "wrist" in lower or "neck" in lower or "nordic" in lower:
            return None
        return "overhand" if "reverse" in lower else "underhand"
    if re.search(r"underhand|reverse.grip|chin.up|supinating", lower):
        return "underhand"
    if equipment in ("barbell", "smith", "ezBar") and re.search(r"press|row|shrug|pull|raise", lower):
        return "overhand"
    if re.search(r"pull-up|pulldown|push-up", lower):
        return "overhand"
    return None


def force_of(name, kind):
    lower = name.lower()
    if re.search(r"\bhold\b|plank|(dead|towel) hang|isometric|pinch|pallof|carry", lower):
        return "hold"
    if kind in ("distanceDuration", "duration") or "stretch" in lower or "wrist extension" in lower:
        return None
    if re.search(r"rear delt fly|reverse fly|knee raise|toes-to-bar|chop|pulldown|pull-up|pullover|\brows?\b|curl|deadlift|pull through|rack pull|shrug|face pull|clean|snatch|good morning", lower):
        return "pull"
    if re.search(r"press|squat|lunge|step|dip|push|extension|pushdown|kickback|thrust|skull|bridge|calf|jerk|jm |fly", lower):
        return "push"
    return None


def swift_string(value):
    return "nil" if value is None else json.dumps(value, ensure_ascii=False)


def swift_list(values):
    return "[" + ", ".join(f'"{v}"' for v in values) + "]"


def main():
    if len(sys.argv) != 2:
        sys.exit("usage: catalog.py <catalog.json>")
    catalog = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    by_id = {item["id"]: item for item in catalog}
    assert len(by_id) == len(catalog), "duplicate ids in the catalogue"

    built_ins = re.findall(r'^\s*e\("([^"]+)"', LIBRARY.read_text(encoding="utf-8"), re.M)
    unknown = set(BUILT_IN) - set(built_ins)
    assert not unknown, f"mapped names that are not built in: {unknown}"
    referenced = set(BUILT_IN.values()) | SKIP | set(NAMES) | set(KINDS) | set(GROUPS) | DURATION | DISTANCE
    for ids in EQUIPMENT.values():
        referenced |= words(ids)
    missing = referenced - set(by_id)
    assert not missing, f"ids not in the catalogue: {sorted(missing)}"

    used = set(BUILT_IN.values())
    taken = {name.lower(): name for name in built_ins}
    additions = []
    for item in catalog:
        if item["id"] in used or item["id"] in SKIP:
            continue
        equipment = equipment_of(item)
        name = name_of(item, equipment)
        assert name.lower() not in taken, f"{item['id']}: name already used: {name}"
        taken[name.lower()] = name
        primary, secondary, tertiary = muscles_of(item)
        group = group_of(item, name, primary)
        if is_mobility(item):
            group = "other"
            primary, secondary, tertiary = [], [], primary + secondary + tertiary
        if is_uncounted(item):
            primary, secondary, tertiary = [], [], primary + secondary + tertiary
        kind = kind_of(item, equipment)
        additions.append({
            "id": item["id"], "name": name, "muscle": group, "kind": kind,
            "equipment": equipment, "primary": primary, "secondary": secondary, "tertiary": tertiary,
            "force": None if is_mobility(item) else force_of(name, kind), "grip": grip_of(name, equipment),
        })

    ids = {name: key for name, key in BUILT_IN.items()}
    ids.update({a["name"]: a["id"] for a in additions})

    lines = [
        "// Generated by scripts/exercises3d/catalog.py. Do not edit by hand.",
        "// Exercise list and muscle shares from github.com/cihataykas/talktofit-3d-exercises (MIT).",
        "",
        "/// The exercises that have a 3D demo: the ones added to the library, and the catalogue id of each.",
        "public enum Demo3DCatalog {",
        "    /// One added exercise. The strings are raw values of the app's MuscleGroup, ExerciseKind,",
        "    /// Equipment, Muscle, Force and Grip enums.",
        "    public struct Entry: Sendable, Equatable {",
        "        public let name, muscle, kind: String",
        "        public let equipment: String?",
        "        public let primary, secondary, tertiary: [String]",
        "        public let force, grip: String?",
        "    }",
        "",
        "    /// The catalogue id for a built-in or added exercise, matched without case.",
        "    public static func id(for name: String) -> String? { ids[name.lowercased()] }",
        "",
        "    public static let additions: [Entry] = [",
    ]
    for a in additions:
        lines.append(
            f"        Entry(name: {swift_string(a['name'])}, muscle: \"{a['muscle']}\", kind: \"{a['kind']}\", "
            f"equipment: {swift_string(a['equipment'])}, primary: {swift_list(a['primary'])}, "
            f"secondary: {swift_list(a['secondary'])}, tertiary: {swift_list(a['tertiary'])}, "
            f"force: {swift_string(a['force'])}, grip: {swift_string(a['grip'])}),")
    lines += ["    ]", "", "    /// Lower-cased exercise name to catalogue id.",
              "    private static let ids: [String: String] = ["]
    for name, key in ids.items():
        lines.append(f'        {swift_string(name.lower())}: "{key}",')
    lines += ["    ]", "}", ""]
    OUTPUT.write_text("\n".join(lines), encoding="utf-8")

    unmapped = [n for n in built_ins if n not in BUILT_IN]
    print(f"catalogue {len(catalog)}, built-ins {len(built_ins)}, mapped {len(BUILT_IN)} "
          f"({len(used)} ids), skipped {len(SKIP)}, additions {len(additions)}")
    print("unmapped built-ins:", ", ".join(unmapped))


if __name__ == "__main__":
    main()
