"""A speed skating session made from our own drill library.

No AI writes this plan: every drill, set, rep and rest comes from
data/speed_drills.json, the same library as the 3D lessons on the website
(frontend/public/speed-skating). Both are written by build.py in the
SpeedSkating project."""
from __future__ import annotations

import json
import random
from pathlib import Path

LIBRARY = json.loads((Path(__file__).parent / "data" / "speed_drills.json").read_text(encoding="utf-8"))
PARTS = [p["key"] for p in LIBRARY]
LEVELS = ["beginner", "intermediate", "advanced"]
DURATIONS = (45, 60, 75, 90)
NAMES = {p["key"]: p["title"] for p in LIBRARY}
DRILLS = {d["key"]: {**d, "part": p["key"]} for p in LIBRARY for d in p["drills"]}

# The whole movement, which a part always ends with.
WHOLE = {"stride": "stride", "corner": "crossover", "start": "full"}
# Starts at full power. One kind in a session is enough, above all for children.
HARD_STARTS = {"first3", "sidestart", "full"}
JUMPS = {"jump", "jumpland"}
NOT_FOR_BEGINNERS = JUMPS | {"sidestart"}
# On the day of a race: wake the body up, nothing tiring.
RACE_DAY = {"stride": ["shift", "dloop", "stride"], "corner": ["lean", "snake", "rightpush"], "start": ["ready", "rock"]}


def clean(value) -> dict | None:
    """What the coach picked, or None if it is not a proper choice."""
    if not isinstance(value, dict):
        return None
    asked = value.get("parts")
    if not isinstance(asked, list):
        return None
    parts = [p for p in PARTS if p in asked]
    if not parts or value.get("level") not in LEVELS:
        return None
    return {"parts": parts, "level": value["level"]}


def _minutes(key: str, level: str) -> int:
    return DRILLS[key]["coach"]["dose"]["minutes"][level]


def _line(key: str, level: str, room: int | None = None) -> dict:
    """One drill with its sets, reps and rest. With less [room] than it needs, it gets fewer sets."""
    drill = DRILLS[key]
    coach, dose = drill["coach"], drill["coach"]["dose"]
    sets, minutes = dose[level]["sets"], dose["minutes"][level]
    if room is not None and room < minutes:
        sets, minutes = max(1, sets * room // minutes), room
    return {
        "name": drill["title"],
        "duration_min": minutes,
        "setup": coach["setup"],
        "coaching_cue": ". ".join(coach["say"]),
        "sets": sets,
        "work": dose[level]["work"],
        "rest": dose[level]["rest"],
        "look_for": [f"{where}: {what}" for where, what in coach["watch"]],
        "fix": [{"see": see, "do": do} for see, do in coach["fix"]],
        "easier": coach["easier"],
        "harder": coach["harder"],
        "safety": coach["safe"],
        "lesson": drill["key"],
    }


def _simple(name: str, minutes: int, setup: str, cue: str) -> dict:
    return {"name": name, "duration_min": minutes, "setup": setup, "coaching_cue": cue}


def _choose(part: str, level: str, minutes: int, rng: random.Random, easy_day: bool) -> list:
    """Drills of one part that fit the time: easy ones first, the whole movement last."""
    whole = WHOLE[part]
    if part == "start" and (easy_day or level == "beginner"):
        whole = "duckwalk" if easy_day else "first3"
    pool = [
        k for k in (d["key"] for p in LIBRARY if p["key"] == part for d in p["drills"])
        if k not in HARD_STARTS and k not in (whole, "position")
        and not (easy_day and k in JUMPS)
        and not (level == "beginner" and k in NOT_FOR_BEGINNERS)
    ]
    # At least half of the time goes to building up to the whole movement.
    left = minutes - min(_minutes(whole, level), max(4, minutes // 2))
    picked = []
    for key in rng.sample(pool, len(pool)):
        if _minutes(key, level) <= left:
            picked.append(key)
            left -= _minutes(key, level)
    picked.sort(key=pool.index)
    lines = [_line(k, level) for k in picked]
    return lines + [_line(whole, level, minutes - sum(d["duration_min"] for d in lines))]


def build(choice: dict, duration: int, proximity: str, flagged: list, rng: random.Random | None = None) -> dict:
    """The plan, in the shape every other session plan has, with the extra detail of each drill."""
    rng = rng or random.Random()
    parts, level = choice["parts"], choice["level"]
    race_day, race_tomorrow = proximity == "match_today", proximity == "match_tomorrow"
    if race_day:
        level = "beginner"
    elif race_tomorrow:
        level = LEVELS[max(0, LEVELS.index(level) - 1)]

    warm, cool = (12, 6) if duration <= 45 else (15, 8)
    each = (duration - warm - cool) // len(parts)
    blocks = []
    for part in parts:
        if race_day:
            drills, room = [], each
            for key in RACE_DAY[part]:
                if _minutes(key, level) <= room:
                    drills.append(_line(key, level))
                    room -= _minutes(key, level)
        else:
            drills = _choose(part, level, each, rng, easy_day=race_tomorrow)
        blocks.append({
            "name": NAMES[part],
            "duration_min": sum(d["duration_min"] for d in drills),
            "objective": next(p["say"] for p in LIBRARY if p["key"] == part),
            "drills": drills,
        })

    # Minutes that no drill fills go to easy skating, so the session adds up.
    spare = duration - warm - cool - sum(b["duration_min"] for b in blocks)
    if spare < 4:
        warm, spare = warm + spare, 0
    position = _line("position", level, 6)
    easy = warm - position["duration_min"]
    blocks.insert(0, {
        "name": "Warm-up",
        "duration_min": warm,
        "objective": "Warm muscles and the right position before anything else",
        "drills": [
            _simple("Easy skating and loosening up", easy,
                    "Easy laps, then ankles, knees, hips and shoulders. Check helmets, guards, laces and the ground.",
                    "You can still talk while you skate"),
            position,
        ],
    })
    if spare > 0:
        blocks.append({
            "name": "Free skating",
            "duration_min": spare,
            "objective": "Use what you practised, without stops",
            "drills": [_simple("Easy laps with one point to think about", spare,
                               "Every skater picks one thing from today and keeps it in mind.", "One thing at a time")],
        })
    blocks.append({
        "name": "Cool-down",
        "duration_min": cool,
        "objective": "Bring the pulse down and stretch",
        "drills": [_simple("Slow laps and stretching", cool,
                           "Slow laps, then thighs, hips, calves and lower back, 30 seconds each.", "Breathe out into the stretch")],
    })

    what = {
        "REST": "No skating today. Watches from the side and counts one thing for the coach.",
        "MODIFIED": "One set less in every drill, and the easier version of it. No jumps and no hard starts.",
        "PUSH": "May do the harder version of the last drill in every part.",
    }
    title = " and ".join([", ".join(NAMES[p] for p in parts[:-1]), NAMES[parts[-1]]]) if len(parts) > 1 else NAMES[parts[0]]
    warning = ""
    if race_day:
        warning = "Race today: only light drills to wake the body up."
    elif race_tomorrow:
        warning = "Race tomorrow: easier level, no jumps and no full starts."
    elif "start" in parts:
        warning = "Starts are heavy on young knees. Full rest between them, and fewer for children who are growing fast."
    return {
        "session_title": f"Speed skating: {title[0]}{title[1:].lower()}",
        "coach_note": "Technique before speed. When the form goes, the set is over.",
        "intensity_level": "Low" if race_day or race_tomorrow else "High" if "start" in parts and level != "beginner" else "Medium",
        "warning": warning,
        "level": level,
        "blocks": blocks,
        "modifications": [
            {"athlete_name": f["athlete_name"], "flag": f["flag"], "modification": what[f["flag"]]} for f in flagged
        ],
    }
