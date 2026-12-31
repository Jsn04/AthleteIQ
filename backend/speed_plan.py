"""Speed skating sessions, and whole weeks, made from our own drill library.

No AI writes these plans: every drill, set, rep and rest comes from
data/speed_drills.json, the same library as the 3D lessons on the website
(frontend/public/speed-skating). Both are written by build.py in the
SpeedSkating project."""
from __future__ import annotations

import json
import random
import re
from pathlib import Path

LIBRARY = json.loads((Path(__file__).parent / "data" / "speed_drills.json").read_text(encoding="utf-8"))
PART = {p["key"]: p for p in LIBRARY}
SKATING = ["stride", "corner", "start"]
LEVELS = ["beginner", "intermediate", "advanced"]
DURATIONS = (45, 60, 75, 90)
OFF_MINUTES = 30
OFF_A_WEEK = 2
DAYS = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
DRILLS = {d["key"]: {**d, "part": p["key"]} for p in LIBRARY for d in p["drills"]}

# The whole movement, which a part always ends with.
WHOLE = {"stride": "stride", "corner": "crossover", "start": "full"}
# Starts at full power. One kind in a session is enough, above all for children.
HARD_STARTS = {"first3", "sidestart", "full"}
JUMPS = {"jump", "jumpland"}
NOT_FOR_BEGINNERS = JUMPS | {"sidestart"}
# On the day of a race: wake the body up, nothing tiring.
RACE_DAY = {"stride": ["shift", "dloop", "stride"], "corner": ["lean", "snake", "rightpush"], "start": ["ready", "rock"]}
# Off the skates: warm-up first, one that ends the session, and the skating movements that always come in.
OFF_WARM = ["skiprope", "hipswing", "lunge", "deepsquat"]
OFF_TECHNIQUE = ["dryskate", "crosswalk", "crossback", "lowwalk", "armstand"]
OFF_STRENGTH = ["updown", "singlesquat", "sidelunge", "jump"]
OFF_LAST = "plank"


def clean(value) -> dict | None:
    """What the coach picked for one session, or None if it is not a proper choice."""
    if not isinstance(value, dict) or value.get("level") not in LEVELS or not isinstance(value.get("parts"), list):
        return None
    if value["parts"] == ["off"]:
        return {"parts": ["off"], "level": value["level"]}
    parts = [p for p in SKATING if p in value["parts"]]
    return {"parts": parts, "level": value["level"]} if parts else None


def clean_week(value) -> dict | None:
    """What the coach picked for a week, or None."""
    if not isinstance(value, dict) or value.get("duration") not in DURATIONS:
        return None
    choice = clean(value)
    days = lambda name: sorted({d for d in value.get(name) or [] if type(d) is int and 0 <= d <= 6}) if isinstance(value.get(name), list) else []
    skate, off, race = days("skate_days"), days("off_days"), value.get("race_day")
    if not choice or choice["parts"] == ["off"] or not skate or len(off) != OFF_A_WEEK:
        return None
    if race is not None and not (type(race) is int and 0 <= race <= 6):
        return None
    return {**choice, "duration": value["duration"], "skate_days": skate, "off_days": off, "race_day": race}


def seconds(text: str) -> int | None:
    """'20 seconds' as a number, so the app can count it down. None for metres, reps or each leg."""
    if text == "no rest":
        return 0
    m = re.fullmatch(r"(?:hold )?(\d+) (second|minute)s?(?:, slow)?", text)
    return int(m[1]) * (60 if m[2] == "minute" else 1) if m else None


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
        "work_sec": seconds(dose[level]["work"]),
        "rest_sec": seconds(dose[level]["rest"]),
        "look_for": [f"{where}: {what}" for where, what in coach["watch"]],
        "fix": [{"see": see, "do": do} for see, do in coach["fix"]],
        "easier": coach["easier"],
        "harder": coach["harder"],
        "safety": coach["safe"],
        "lesson": key,
        "part": drill["part"],
    }


def _simple(name: str, minutes: int, setup: str, cue: str) -> dict:
    return {"name": name, "duration_min": minutes, "setup": setup, "coaching_cue": cue}


def _pick(pool: list, minutes: int, level: str, rng: random.Random, used: set) -> list:
    """Drills from [pool] that fit into the time, the ones not used yet this week first. In the library's order."""
    picked = []
    for key in sorted(rng.sample(pool, len(pool)), key=lambda k: k in used):
        if _minutes(key, level) <= minutes:
            picked.append(key)
            minutes -= _minutes(key, level)
    return sorted(picked, key=pool.index)


def _choose(part: str, level: str, minutes: int, rng: random.Random, easy_day: bool, used: set) -> list:
    """Drills of one part that fit the time: easy ones first, the whole movement last."""
    whole = WHOLE[part]
    if part == "start" and (easy_day or level == "beginner"):
        whole = "duckwalk" if easy_day else "first3"
    pool = [
        d["key"] for d in PART[part]["drills"]
        if d["key"] not in HARD_STARTS and d["key"] not in (whole, "position")
        and not (easy_day and d["key"] in JUMPS)
        and not (level == "beginner" and d["key"] in NOT_FOR_BEGINNERS)
    ]
    # At least half of the time goes to building up to the whole movement.
    left = minutes - min(_minutes(whole, level), max(4, minutes // 2))
    lines = [_line(k, level) for k in _pick(pool, left, level, rng, used)]
    return lines + [_line(whole, level, minutes - sum(d["duration_min"] for d in lines))]


def _block(name: str, objective: str, drills: list) -> dict:
    return {"name": name, "duration_min": sum(d["duration_min"] for d in drills), "objective": objective, "drills": drills}


def _level_for(level: str, proximity: str) -> str:
    if proximity == "match_today":
        return "beginner"
    return LEVELS[max(0, LEVELS.index(level) - 1)] if proximity == "match_tomorrow" else level


def _off_skates(level: str, proximity: str, rng: random.Random, used: set) -> list:
    """Half an hour in running shoes: warm up, skating movements, strength, and a strong middle."""
    easy = proximity in ("match_today", "match_tomorrow")
    warm = [_line(k, level) for k in OFF_WARM]
    last = _line(OFF_LAST, level)
    stretch = 3
    left = OFF_MINUTES - stretch - sum(d["duration_min"] for d in warm) - last["duration_min"]
    strength = [k for k in OFF_STRENGTH if not (k in JUMPS and (easy or level == "beginner"))]
    technique = _pick(OFF_TECHNIQUE, left if easy else left - max(min(_minutes(k, level) for k in strength), left * 2 // 5), level, rng, used)
    left -= sum(_minutes(k, level) for k in technique)
    power = [] if easy else _pick(strength, left, level, rng, used)
    left -= sum(_minutes(k, level) for k in power)
    end = [last, _simple("Stretching", stretch + left, "Thighs, hips, calves and lower back, 30 seconds each.", "Breathe out into the stretch")]
    return [
        _block("Warm-up", "Get warm and loosen hips, knees and ankles", warm),
        _block("Skating in shoes", "The movements of skating, without skates", [_line(k, level) for k in technique]),
        *([_block("Strength", "Legs that can stay low", [_line(k, level) for k in power])] if power else []),
        _block("Middle and cool-down", "A strong middle holds the low position", end),
    ]


def _on_skates(parts: list, level: str, duration: int, proximity: str, rng: random.Random, used: set) -> list:
    warm, cool = (12, 6) if duration <= 45 else (15, 8)
    each = (duration - warm - cool) // len(parts)
    blocks = []
    for part in parts:
        if proximity == "match_today":
            drills, room = [], each
            for key in RACE_DAY[part]:
                if _minutes(key, level) <= room:
                    drills.append(_line(key, level))
                    room -= _minutes(key, level)
        else:
            drills = _choose(part, level, each, rng, proximity == "match_tomorrow", used)
        blocks.append(_block(PART[part]["title"], PART[part]["say"], drills))

    # Minutes that no drill fills go to easy skating, so the session adds up.
    spare = duration - warm - cool - sum(b["duration_min"] for b in blocks)
    if spare < 4:
        warm, spare = warm + spare, 0
    position = _line("position", level, 6)
    loosen = _simple("Easy skating and loosening up", warm - position["duration_min"],
                     "Easy laps, then ankles, knees, hips and shoulders. Check helmets, guards, laces and the ground.",
                     "You can still talk while you skate")
    blocks.insert(0, _block("Warm-up", "Warm muscles and the right position before anything else", [loosen, position]))
    if spare:
        blocks.append(_block("Free skating", "Use what you practised, without stops", [
            _simple("Easy laps with one point to think about", spare,
                    "Every skater picks one thing from today and keeps it in mind.", "One thing at a time")]))
    blocks.append(_block("Cool-down", "Bring the pulse down and stretch", [
        _simple("Slow laps and stretching", cool,
                "Slow laps, then thighs, hips, calves and lower back, 30 seconds each.", "Breathe out into the stretch")]))
    return blocks


def _title(parts: list) -> str:
    names = [PART[p]["title"] for p in parts]
    text = names[0] if len(names) == 1 else ", ".join(names[:-1]) + " and " + names[-1]
    return text[0] + text[1:].lower()


def build(choice: dict, duration: int, proximity: str, flagged: list, rng: random.Random | None = None, used: set | None = None) -> dict:
    """One session, in the shape every other session plan has, with the extra detail of each drill."""
    rng, used = rng or random.Random(), used if used is not None else set()
    parts, off = choice["parts"], choice["parts"] == ["off"]
    level = _level_for(choice["level"], proximity)
    race_day, race_tomorrow = proximity == "match_today", proximity == "match_tomorrow"
    blocks = _off_skates(level, proximity, rng, used) if off else _on_skates(parts, level, duration, proximity, rng, used)
    used.update(d["lesson"] for b in blocks for d in b["drills"] if "lesson" in d)

    what = {
        "REST": "Does not train today. Watches from the side and counts one thing for the coach.",
        "MODIFIED": "One set less in every drill, and the easier version of it. No jumps and no hard starts.",
        "PUSH": "May do the harder version of the last drill in every part.",
    }
    warning = ""
    if race_day:
        warning = "Race today: only light drills to wake the body up."
    elif race_tomorrow:
        warning = "Race tomorrow: easier level, no jumps and no full starts."
    elif "start" in parts:
        warning = "Starts are heavy on young knees. Full rest between them, and fewer for children who are growing fast."
    return {
        "session_title": "Off skates: warm-up, technique and strength" if off else f"Speed skating: {_title(parts)}",
        "coach_note": "Technique before speed. When the form goes, the set is over.",
        "intensity_level": "Low" if race_day or race_tomorrow else "High" if "start" in parts and level != "beginner" else "Medium",
        "warning": warning,
        "level": level,
        "kind": "off" if off else "skate",
        "blocks": blocks,
        "modifications": [
            {"athlete_name": f["athlete_name"], "flag": f["flag"], "modification": what[f["flag"]]} for f in flagged
        ],
    }


def _parts_of_the_week(parts: list, sessions: int) -> list:
    """What to work on in each session. Starts at most twice, never two sessions in a row."""
    turns, starts = [], 0
    base = [p for p in parts if p != "start"]
    for i in range(sessions):
        today = [base[i % len(base)]] if base else []
        if "start" in parts and starts < 2 and i % 2 == (0 if not base else 1 if sessions > 1 else 0):
            today.append("start")
            starts += 1
        elif len(base) > 1 and i % 3 == 2:
            today = list(base)
        turns.append([p for p in SKATING if p in today] or ["stride"])
    return turns


def build_week(choice: dict, rng: random.Random | None = None) -> dict:
    """Monday to Sunday: the skating sessions, and off-skate training twice."""
    rng, used = rng or random.Random(), set()
    race = choice["race_day"]
    near = {race: "match_today", (race - 1): "match_tomorrow"} if race is not None else {}
    turns = iter(_parts_of_the_week(choice["parts"], len(choice["skate_days"])))
    days = []
    for d, name in enumerate(DAYS):
        proximity, sessions = near.get(d, "no_match"), []
        # Off the skates comes first: it needs fresh legs, and it warms up for skating.
        if d in choice["off_days"]:
            sessions.append(build({"parts": ["off"], "level": choice["level"]}, OFF_MINUTES, proximity, [], rng, used))
        if d in choice["skate_days"]:
            sessions.append(build({"parts": next(turns), "level": choice["level"]}, choice["duration"], proximity, [], rng, used))
        days.append({"day": name, "race": d == race, "minutes": sum(b["duration_min"] for s in sessions for b in s["blocks"]), "sessions": sessions})
    note = "Before every session, look at who is ready to train today and take it easier with the others."
    if choice["off_days"][1] - choice["off_days"][0] in (1, 6):
        note += " The two off-skate days are next to each other. A day between them is better."
    return {"title": "Week plan", "level": choice["level"], "note": note, "days": days}


def swap(key: str, level: str, minutes: int, used: list, rng: random.Random | None = None) -> dict | None:
    """Another drill of the same kind for the same time, or None when there is no other."""
    if key not in DRILLS or level not in LEVELS or type(minutes) is not int or not 1 <= minutes <= 60:
        return None
    part = DRILLS[key]["part"]
    group = next((g for g in (OFF_WARM, OFF_TECHNIQUE, OFF_STRENGTH) if key in g), None) or [d["key"] for d in PART[part]["drills"]]
    others = [
        k for k in group
        if k != key and k not in used and k != "position"
        and (k in HARD_STARTS) == (key in HARD_STARTS)
        and not (k in JUMPS and key not in JUMPS)
        and not (level == "beginner" and k in NOT_FOR_BEGINNERS)
    ]
    if not others:
        return None
    line = _line((rng or random.Random()).choice(others), level, minutes)
    return {**line, "duration_min": minutes}
