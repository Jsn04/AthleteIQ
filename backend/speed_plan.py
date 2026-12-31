"""Speed skating sessions, and whole weeks, made from our own drill library.

Every skating session: 5 minutes of free laps, drills, then what the coach added
(sprints, leading and pacing, a game), and 5 slow minutes the other way round.

No AI writes these plans: every drill, set, rep and rest comes from
data/speed_drills.json, the same library as the 3D lessons on the website
(frontend/public/speed-skating), and from training_sets.py. Both are written by build.py in the
SpeedSkating project."""
from __future__ import annotations

import json
import random
import re
from pathlib import Path

from training_sets import GAMES, SETS

LIBRARY = json.loads((Path(__file__).parent / "data" / "speed_drills.json").read_text(encoding="utf-8"))
PART = {p["key"]: p for p in LIBRARY}
SKATING = ["stride", "corner", "start"]
LEVELS = ["beginner", "intermediate", "advanced"]
DURATIONS = (45, 60, 75, 90)
OFF_MINUTES = 30
OFF_A_WEEK = 2
WARM, COOL = 5, 5
# What a coach can add to the drills, and how the time is shared out.
EXTRAS = ["sprint", "pace", "game"]
SHARE = {"drills": 1.0, "sprint": 1.0, "pace": 1.2, "game": 0.6}
EXTRA_NAMES = {"sprint": "Sprints", "pace": "Leading and pacing", "game": "Game"}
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
    add = value.get("add") if isinstance(value.get("add"), list) else []
    return {"parts": parts, "level": value["level"], "add": [e for e in EXTRAS if e in add]} if parts else None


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


def _set(key: str, level: str, room: int) -> dict | None:
    """A set of sprints or pacing that fits into the time, with fewer repeats when it is short. None when it does not fit."""
    s = SETS[key]
    if "fill" in s:
        minutes = min(room, s["fill"][level])
        if minutes < 5:
            return None
        sets, work, rest = 1, f"{minutes} minutes", "no rest"
    else:
        full, work, takes, rest = s["dose"][level]
        one = takes + seconds(rest)
        sets = min(full, room * 60 // one)
        if sets < min(2, full):
            return None
        minutes = -(-sets * one // 60)
    return {
        "name": s["name"], "duration_min": minutes, "setup": s["setup"], "coaching_cue": ". ".join(s["say"]),
        "sets": sets, "work": work, "rest": rest, "work_sec": seconds(work), "rest_sec": seconds(rest),
        "look_for": [f"{where}: {what}" for where, what in s["watch"]],
        "fix": [{"see": see, "do": do} for see, do in s["fix"]],
        "easier": s["easier"], "harder": s["harder"], "safety": None,
        "training": key, "show": s["show"], "part": s["kind"],
    }


def _game(key: str, minutes: int | None = None) -> dict:
    name, usual, show, setup, cue, safety = GAMES[key]
    return {**_simple(name, minutes or usual, setup, cue), "safety": safety, "training": key, "show": show, "part": "game"}


def _extra(kind: str, level: str, room: int, rng: random.Random, used: set) -> list:
    """Sprints, pacing or a game for about this many minutes. What the week has not had yet comes first."""
    if kind == "game":
        key = min(rng.sample(list(GAMES), len(GAMES)), key=lambda k: k in used)
        return [_game(key, max(6, min(room, 12)))]
    lines, keys = [], [k for k, s in SETS.items() if s["kind"] == kind]
    for key in sorted(rng.sample(keys, len(keys)), key=lambda k: k in used):
        line = _set(key, level, room)
        if line:
            lines.append(line)
            room -= line["duration_min"]
    return sorted(lines, key=lambda d: keys.index(d["training"]))


def _pick(pool: list, minutes: int, level: str, rng: random.Random, used: set) -> list:
    """Drills from [pool] that fit into the time, the ones not used yet this week first. In the library's order."""
    picked = []
    for key in sorted(rng.sample(pool, len(pool)), key=lambda k: k in used):
        if _minutes(key, level) <= minutes:
            picked.append(key)
            minutes -= _minutes(key, level)
    return sorted(picked, key=pool.index)


def _choose(part: str, level: str, minutes: int, rng: random.Random, easy_day: bool, used: set, sprints: bool = False) -> list:
    """Drills of one part that fit the time: easy ones first, the whole movement last."""
    whole = WHOLE[part]
    if part == "start" and (easy_day or sprints or level == "beginner"):
        whole = "duckwalk" if easy_day or sprints else "first3"       # sprints are hard enough for one day
    pool = [
        d["key"] for d in PART[part]["drills"]
        if d["key"] not in HARD_STARTS and d["key"] != whole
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


def _on_skates(parts: list, add: list, level: str, duration: int, proximity: str, rng: random.Random, used: set, soft: bool = False) -> list:
    race_day, day_before = proximity == "match_today", proximity == "match_tomorrow"
    # On the day of a race nothing is added, and the day before only a game.
    add = [] if race_day else [e for e in add if e == "game"] if day_before else add
    room = duration - WARM - COOL
    whole = SHARE["drills"] + sum(SHARE[e] for e in add)
    extras = {e: _extra(e, level, int(room * SHARE[e] / whole), rng, used) for e in add}
    room -= sum(d["duration_min"] for lines in extras.values() for d in lines)

    blocks, each = [], room // len(parts)
    for part in parts:
        if race_day:
            drills, left = [], each
            for key in RACE_DAY[part]:
                if _minutes(key, level) <= left:
                    drills.append(_line(key, level))
                    left -= _minutes(key, level)
        else:
            drills = _choose(part, level, each, rng, day_before, used, soft or "sprint" in add)
        blocks.append(_block(PART[part]["title"], PART[part]["say"], drills))

    # Minutes that no drill fills: a water break, or easy laps when there are more.
    spare = room - sum(b["duration_min"] for b in blocks)
    if 0 < spare < 5:
        blocks[-1] = _block(blocks[-1]["name"], blocks[-1]["objective"], blocks[-1]["drills"] + [
            _simple("Water break", spare, "Everybody drinks. Check laces and helmets.", "Small sips")])
    elif spare:
        blocks.append(_block("Free skating", "Use what you practised, without stops", [
            _simple("Easy laps with one point to think about", spare,
                    "Every skater picks one thing from today and keeps it in mind.", "One thing at a time")]))
    goal = {"sprint": "Full speed, full rest", "pace": "Hold a pace, and learn to lead", "game": "Fun on skates to end with"}
    blocks += [_block(EXTRA_NAMES[e], goal[e], extras[e]) for e in add if extras[e]]
    return [
        _block("Warm-up", "Get warm and get used to the skates", [
            _simple("Free laps", WARM, "Casual rounds on skates, from slow to medium pace. Check helmets, guards and laces first.", "You can still talk while you skate")]),
        *blocks,
        _block("Cool-down", "Bring the pulse down", [
            _simple("Slow laps the other way round", COOL, "Skate slowly in the opposite direction and let the arms and legs go loose.", "Slow and easy")]),
    ]


def _title(parts: list, holds: list) -> str:
    join = lambda n: n[0] if len(n) == 1 else ", ".join(n[:-1]) + " and " + n[-1]
    text = join([PART[p]["title"] for p in parts])
    more = [{"sprint": "sprints", "pace": "pacing", "game": "a game"}[e] for e in holds]
    return text[0] + text[1:].lower() + (f" with {join(more)}" if more else "")


def build(choice: dict, duration: int, proximity: str, flagged: list, rng: random.Random | None = None, used: set | None = None) -> dict:
    """One session, in the shape every other session plan has, with the extra detail of each drill."""
    rng, used = rng or random.Random(), used if used is not None else set()
    parts, off = choice["parts"], choice["parts"] == ["off"]
    level = _level_for(choice["level"], proximity)
    race_day, race_tomorrow = proximity == "match_today", proximity == "match_tomorrow"
    add = choice.get("add") or []
    blocks = _off_skates(level, proximity, rng, used) if off else _on_skates(parts, add, level, duration, proximity, rng, used, bool(choice.get("soft")))
    lines = [d for b in blocks for d in b["drills"]]
    used.update(d.get("lesson") or d.get("training") for d in lines)
    holds = [e for e in EXTRAS if any(d.get("part") == e for d in lines)]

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
    elif "sprint" in holds:
        warning = "Sprints today. No sprints or hard starts on the day before or after."
    elif "start" in parts:
        warning = "Starts are heavy on young knees. Full rest between them, and fewer for children who are growing fast."
    return {
        "session_title": "Off skates: warm-up, technique and strength" if off else f"Speed skating: {_title(parts, holds)}",
        "coach_note": "Technique before speed. When the form goes, the set is over.",
        "intensity_level": "Low" if race_day or race_tomorrow else "High" if "sprint" in holds or ("start" in parts and level != "beginner") else "Medium",
        "warning": warning,
        "level": level,
        "kind": "off" if off else "skate",
        "holds": holds,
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


def _adds_of_the_week(add: list, days: list, near: dict) -> dict:
    """Sprints and pacing take turns, so there is always a day between two sprint days. A game ends every day."""
    out, sprinted, last = {}, -9, "pace"
    for d in days:
        fast = "sprint" in add and d - sprinted > 1 and (last != "sprint" or "pace" not in add) and d not in near
        main = "sprint" if fast else "pace" if "pace" in add else None
        if main:
            last = main
        if main == "sprint":
            sprinted = d
        out[d] = [e for e in EXTRAS if e == main or (e == "game" and "game" in add)]
    return out


def build_week(choice: dict, rng: random.Random | None = None) -> dict:
    """Monday to Sunday: the skating sessions, and off-skate training twice."""
    rng, used = rng or random.Random(), set()
    race = choice["race_day"]
    near = {race: "match_today", (race - 1): "match_tomorrow"} if race is not None else {}
    turns = iter(_parts_of_the_week(choice["parts"], len(choice["skate_days"])))
    adds = _adds_of_the_week(choice.get("add") or [], choice["skate_days"], near)
    days = []
    for d, name in enumerate(DAYS):
        proximity, sessions = near.get(d, "no_match"), []
        # Off the skates comes first: it needs fresh legs, and it warms up for skating.
        if d in choice["off_days"]:
            sessions.append(build({"parts": ["off"], "level": choice["level"]}, OFF_MINUTES, proximity, [], rng, used))
        if d in choice["skate_days"]:
            sessions.append(build({"parts": next(turns), "level": choice["level"], "add": adds[d], "soft": any("sprint" in adds.get(x, []) for x in (d - 1, d + 1))}, choice["duration"], proximity, [], rng, used))
        days.append({"day": name, "race": d == race, "minutes": sum(b["duration_min"] for s in sessions for b in s["blocks"]), "sessions": sessions})
    note = "Before every session, look at who is ready to train today and take it easier with the others."
    if choice["off_days"][1] - choice["off_days"][0] in (1, 6):
        note += " The two off-skate days are next to each other. A day between them is better."
    return {"title": "Week plan", "level": choice["level"], "note": note, "days": days}


def swap(key: str, level: str, minutes: int, used: list, rng: random.Random | None = None) -> dict | None:
    """Another drill of the same kind for the same time, or None when there is no other."""
    if level not in LEVELS or type(minutes) is not int or not 1 <= minutes <= 60:
        return None
    rng = rng or random.Random()
    if key in GAMES:
        others = [k for k in GAMES if k != key and k not in used]
        return _game(rng.choice(others), minutes) if others else None
    if key in SETS:
        lines = [_set(k, level, minutes) for k, s in SETS.items() if k != key and k not in used and s["kind"] == SETS[key]["kind"]]
        lines = [line for line in lines if line]
        return {**rng.choice(lines), "duration_min": minutes} if lines else None
    if key not in DRILLS:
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
    line = _line(rng.choice(others), level, minutes)
    return {**line, "duration_min": minutes}
