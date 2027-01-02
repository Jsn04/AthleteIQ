"""How an athlete is doing over time: their results, what the coach writes and how they feel.

Two kinds of result share one table: how well the coach thought they trained
(out of 5, asked while logging a session) and anything measured, such as a
500 m time or a squat.
"""
import logging
from datetime import date, datetime, timedelta, timezone

from fastapi import APIRouter, HTTPException, Query, Request

import note_sentiment
from alert_thresholds import ready_level
from access import me
from db import safe_query
from limiter import limiter
from passes import COACH
from trial import require_active_trial

router = APIRouter()
log = logging.getLogger(__name__)

RATING = "Coach rating"
# How the assistant read a note, from 1 (worrying) to 5 (positive). Never shown as a result.
NOTE = "Note tone"
_IST = timezone(timedelta(hours=5, minutes=30))
# Units where a smaller number is the better result.
_LOWER = {"sec"}
UNITS = ("sec", "m", "cm", "kg", "reps", "points")


def rating_row(academy_id: str, athlete_name: str, rating) -> dict | None:
    """The row for a coach's rating of one session, or None when it wasn't given."""
    try:
        value = int(rating)
    except (TypeError, ValueError):
        return None
    if not 1 <= value <= 5:
        return None
    return {"academy_id": academy_id, "athlete_name": athlete_name, "metric": RATING,
            "value": value, "unit": "/5", "lower_is_better": False}


def result_row(academy_id: str, athlete_name: str, result) -> dict | None:
    """The row for something measured during a session, or None when it wasn't, or doesn't make sense."""
    if not isinstance(result, dict):
        return None
    try:
        metric, unit = _measured(result)
        value = _value(result.get("value"))
    except HTTPException:
        return None
    return {"academy_id": academy_id, "athlete_name": athlete_name, "metric": metric, "value": value,
            "unit": unit, "lower_is_better": unit in _LOWER}


def _when(row) -> datetime:
    at = datetime.fromisoformat(str(row["created_at"]).replace("Z", "+00:00"))
    return (at if at.tzinfo else at.replace(tzinfo=timezone.utc)).astimezone(_IST)


def _mean(values):
    return sum(values) / len(values)


def trend(rows: list) -> dict:
    """One result over time. Rows are oldest first and share a metric."""
    values = [float(r["value"]) for r in rows]
    lower = bool(rows[-1].get("lower_is_better"))
    # One good day is not a trend, so a longer run compares its ends.
    n = 3 if len(values) >= 6 else 1
    then, now = _mean(values[:n]), _mean(values[-n:])
    change = now - then
    better = -change if lower else change
    percent = round(abs(change) / abs(then) * 100, 1) if then else 0
    if len(values) < 2:
        direction = "new"
    elif percent < 1:
        direction = "same"
    else:
        direction = "better" if better > 0 else "worse"
    return {
        "metric": rows[-1]["metric"],
        "unit": rows[-1].get("unit") or "",
        "lower_is_better": lower,
        "points": [{"id": r["id"], "date": _when(r).date().isoformat(), "value": v} for r, v in zip(rows, values)],
        "then": round(then, 2),
        "now": round(now, 2),
        "best": min(values) if lower else max(values),
        "change": round(change, 2),
        "percent": percent,
        "direction": direction,
    }


def weeks_of(sessions: list, today: date, count: int = 8) -> list:
    """Sessions and minutes for each of the last weeks, oldest first."""
    monday = today - timedelta(days=today.weekday())
    weeks = [{"week": (monday - timedelta(weeks=k)).isoformat(), "sessions": 0, "minutes": 0}
             for k in range(count - 1, -1, -1)]
    at = {w["week"]: w for w in weeks}
    for s in sessions:
        minutes = s.get("duration") or 0
        if s.get("attended") is False or not minutes:
            continue
        day = _when(s).date()
        week = at.get((day - timedelta(days=day.weekday())).isoformat())
        if week:
            week["sessions"] += 1
            week["minutes"] += minutes
    return weeks


# How far back the whole picture looks.
_PICTURE_DAYS = 56


# How much each side says about performance. The coach watches every session, so
# their notes say most. Feeling good is not the same as performing well.
_WEIGHTS = {"notes": .6, "timing": .3, "wellness": .1}
# How far the three together have to lean before it is called a change.
_LEAN = .25


def _part(direction, level, text, points, signal):
    return {"direction": direction, "level": level, "text": text, "points": points,
            "signal": round(max(-1.0, min(1.0, signal)), 2)}


def direction_of(timing, notes, wellness) -> tuple:
    """Which way an athlete is going, and how clearly. Check-ins alone don't say."""
    if not (timing or notes):
        return None, 0.0
    sides = [(_WEIGHTS[k], p["signal"]) for k, p in (("timing", timing), ("notes", notes), ("wellness", wellness)) if p]
    lean = sum(w * v for w, v in sides) / sum(w for w, _ in sides)
    return "better" if lean >= _LEAN else "worse" if lean <= -_LEAN else "same", round(lean, 2)


def _moved(values: list, small: float) -> tuple:
    """Where a run of values started, where it is now, and which way it went."""
    n = max(1, min(7, len(values) // 2))
    then, now = _mean(values[:n]), _mean(values[-n:])
    return then, now, "same" if abs(now - then) < small else "better" if now > then else "worse"


def timing_part(results: list, you: bool) -> dict | None:
    """The result that says most: a time when there is one, and the one logged most often."""
    measured = [r for r in results if r["metric"] != RATING and len(r["points"]) > 1]
    if not measured:
        return None
    r = max(measured, key=lambda r: (r["unit"] == "sec", len(r["points"]), r["points"][-1]["date"]))
    word = ("faster" if r["direction"] == "better" else "slower") if r["unit"] == "sec" else \
        ("better" if r["direction"] == "better" else "lower")
    text = f"{r['metric']}: about the same" if r["direction"] == "same" else f"{r['metric']}: {r['percent']:g}% {word}"
    others = [o for o in measured if o is not r]
    alike = [o for o in others if o["direction"] == r["direction"]]
    if alike and r["direction"] != "same":
        text += f", and {' and '.join(o['metric'] for o in alike[:2])} too"
    level = {"better": "green", "same": "green", "worse": "red"}[r["direction"]]
    return _part(r["direction"], level, text + ".", [p["value"] * (-1 if r["lower_is_better"] else 1) for p in r["points"]][-12:],
                 {"better": 1, "worse": -1}.get(r["direction"], 0) * min(1, r["percent"] / 5))


def notes_part(sessions: list, read_by_ai: dict) -> dict | None:
    """How the coach's notes have sounded. Sessions are oldest first."""
    tones = []
    for s in sessions:
        said = (s.get("coach_notes") or "").strip()
        # Sitting out says nothing about how well somebody trains; an exam isn't a bad session.
        if not said or s.get("attended") is False or said.casefold().startswith("sat out"):
            continue
        tone = read_by_ai.get((_when(s).date().isoformat()))
        tone = note_sentiment.read(s["coach_notes"]) if tone is None else tone
        if tone is not None:
            tones.append(tone)
    if len(tones) < 2:
        return None
    then, now, direction = _moved(tones, .2)
    latest = tones[-5:]
    now = _mean(latest)
    level = "green" if now >= .2 else "red" if now <= -.35 else "yellow"
    good, bad = sum(t > .15 for t in latest), sum(t < -.15 for t in latest)
    text = f"{bad} of the last {len(latest)} notes are worrying" if bad > good else \
        f"{good} of the last {len(latest)} notes are positive" if good else "The latest notes are neutral"
    if direction != "same" and len(tones) >= 6:
        text += ", better than before" if direction == "better" else ", down from before"
    # Good notes count, and so does getting better ones than before.
    return _part(direction, level, text + ".", [round(t, 2) for t in tones[-12:]], .6 * now + .8 * (now - then))


def wellness_part(checkins: list, you: bool) -> dict | None:
    """How they have been feeling, out of 100. Check-ins are oldest first; the last of a day counts."""
    days = {}
    for c in checkins:
        if all(isinstance(c.get(k), (int, float)) for k in ("energy", "sleep", "soreness", "mood")):
            days[_when(c).date()] = round(c["energy"] * 3 + c["sleep"] * 3 + (10 - c["soreness"]) * 2.5 + c["mood"] * 1.5)
    values = list(days.values())
    if len(values) < 3:
        return None
    then, now, direction = _moved(values, 5)
    level = ready_level(now)
    who = "You feel" if you else "They feel"
    text = {"green": f"{who} good", "yellow": f"{who} run down", "red": f"{who} worn out"}[level] + f" ({round(now)} out of 100"
    text += ")" if direction == "same" else f", {'up' if now > then else 'down'} from {round(then)})"
    return _part(direction, level, text + ".", values[-12:], (now - 60) / 40 + (now - then) / 25)


def picture(timing, notes, wellness, you: bool = False, at_risk: bool = False) -> dict | None:
    """What the three say together, never arguing with a high injury risk. The same slower time
    means rest for one athlete and practice for another."""
    if not (timing or notes or wellness):
        return None
    tired = bool(wellness and wellness["level"] in ("yellow", "red"))
    doubts = bool(notes and notes["level"] == "red")
    low = tired or at_risk or (doubts and not wellness)
    their = "your" if you else "their"
    signs = [t for t, on in ((f"{their} check-ins", tired), ("your last few sessions" if you else "the coach's notes", doubts),
                             ("a high injury risk", at_risk)) if on]
    said = signs[0] if len(signs) == 1 else f"{', '.join(signs[:-1])} and {signs[-1]}" if signs else ""
    why = f"{said} {'shows' if signs == ['a high injury risk'] else 'show'} it"
    who, are = ("You", "are") if you else ("They", "are")
    way, lean = direction_of(timing, notes, wellness)
    if way == "better" and not low:
        out = ("green", "Improving", "Training is going well" + (
            f" and {their} body is coping. Keep the training as it is." if wellness else "."))
    elif way == "better":
        out = ("yellow", "Improving, but at a cost", f"Training is going well, but {who.lower()} {are} running low: {why}. Ease off before it starts to show.")
    elif way == "worse" and low:
        out = ("red", "Slipping, and worn out", f"Performance is dropping while {who.lower()} {are} run down: {why}. Rest comes first. Speed comes back once {who.lower()} recover.")
    elif way == "worse" and not wellness:
        out = ("yellow", "Slipping", f"Performance is dropping. A daily check-in would show whether {who.lower()} {are} tired or need practice.")
    elif way == "worse":
        out = ("yellow", "Slipping, but not tired",
               f"Performance is dropping although {who.lower()} feel fine, so look at technique and what {who.lower()} {are} practising.")
    elif way == "same" and timing and notes and not low and timing["signal"] * notes["signal"] < 0 \
            and min(abs(timing["signal"]), abs(notes["signal"])) >= _LEAN:
        out = ("yellow", "Mixed signs", ("Sessions look good, but results are dropping." if timing["signal"] < 0 else
                                         "Results are getting better, but sessions look harder.") + " Worth a closer look.")
    elif way == "same":
        out = ("yellow", "Steady, but running low", f"Performance is holding, but {who.lower()} {are} running low: {why}. Ease off for a few days.") if low else \
            ("green", "Holding steady", "Performance is steady" + (f" and {who.lower()} feel fine." if wellness else "."))
    elif low:
        out = ("yellow", "Running low", f"{who} {are} running low: {why}. " + (
            "Ease off for a few days." if you else "Write a short note at the next session to follow performance too."))
    else:
        out = ("green", "Feeling good", "Your coach's sessions will show how your performance is going." if you else
               "Write a short note when you log a session, and performance shows here.")
    parts = [{"key": k, "label": label, **p} for k, label, p in
             (("notes", "Coach's notes", None if you else notes), ("timing", "Results", timing), ("wellness", "Wellness", wellness)) if p]
    return {"level": out[0], "title": out[1], "text": out[2], "direction": way, "lean": lean, "parts": parts}


async def read_notes(academy_id: str, logs: list):
    """Has the assistant read the notes of a session that was just saved, all in one go. Runs after the answer is sent."""
    noted = [r for r in logs if len((r.get("coach_notes") or "").strip()) >= 4]
    scores = await note_sentiment.ask([r["coach_notes"] for r in noted])
    rows = [{"academy_id": academy_id, "athlete_name": r["athlete_name"], "metric": NOTE, "value": round(3 + 2 * s, 2),
             "unit": "", "lower_is_better": False} for r, s in zip(noted, scores) if s is not None]
    if rows:
        try:
            safe_query(lambda sb: sb.table("performance_logs").insert(rows).execute())
        except Exception as e:
            log.warning("note tones not saved: %s", e)


def _look(logs: list, sessions: list, checkins: list, you: bool = False) -> dict:
    """Everything the performance pages say about one athlete. Rows are oldest first."""
    by_metric: dict = {}
    read_by_ai = {}
    for r in logs:
        if r["metric"] == NOTE:
            read_by_ai[_when(r).date().isoformat()] = (float(r["value"]) - 3) / 2
            continue
        by_metric.setdefault(r["metric"].strip().casefold(), []).append(r)
    results = [trend(r) for r in by_metric.values()]
    # The coach's own rating first, then whatever was measured last.
    results.sort(key=lambda t: t["points"][-1]["date"], reverse=True)
    results.sort(key=lambda t: t["metric"] != RATING)

    cut = datetime.now(_IST) - timedelta(days=_PICTURE_DAYS)
    lately = lambda found: [r for r in found if _when(r) >= cut]
    checkins = [c for c in checkins if not c.get("logged_by")]
    # It counts for everybody, but only the coach is shown what they wrote.
    notes = notes_part(lately(sessions), read_by_ai)
    from routes.ai import calculate_readiness, score_injury_risk
    newest = (sessions[::-1][:28], checkins[::-1][:28], [])
    at_risk = score_injury_risk(*newest, calculate_readiness(*newest))["risk_level"] == "red"
    timing = timing_part(results, you)
    return {
        "results": results,
        "weeks": weeks_of(sessions, datetime.now(_IST).date()),
        "timing": timing,
        "notes": notes,
        "picture": picture(timing, notes, wellness_part(lately(checkins), you), you, at_risk),
    }


def _since(days: int) -> str:
    return (datetime.now(timezone.utc) - timedelta(days=days)).isoformat()


def _whole_team(table: str, academy_id: str, days: int) -> dict:
    """An academy's rows by athlete, oldest first. The database hands out 1000 at a time."""
    found, page = [], 1000
    while True:
        rows = safe_query(
            lambda sb: sb.table(table).select("*").eq("academy_id", academy_id)
            .gte("created_at", _since(days)).order("created_at").order("id")
            .range(len(found), len(found) + page - 1).execute()
        ).data or []
        found += rows
        if len(rows) < page or len(found) >= 20000:
            break
    by_name: dict = {}
    for r in found:
        by_name.setdefault((r.get("athlete_name") or "").strip().casefold(), []).append(r)
    return by_name


_GROUPS = {"better": "improving", "same": "steady", "worse": "slipping"}


@router.get("")
def get_team(academy_id: str = Query(...)):
    """Who is improving and who is not, for the whole team at once."""
    if not academy_id:
        raise HTTPException(status_code=400, detail="academy_id is required")
    try:
        athletes = safe_query(
            lambda sb: sb.table("athletes").select("id, name, sport")
            .eq("academy_id", academy_id).eq("is_deleted", False).execute()
        ).data or []
        logs = _whole_team("performance_logs", academy_id, 180)
        sessions = _whole_team("training_logs", academy_id, _PICTURE_DAYS + 7)
        checkins = _whole_team("checkins", academy_id, _PICTURE_DAYS + 7)
        team, measured = [], {}
        for a in athletes:
            key = (a.get("name") or "").strip().casefold()
            look = _look(logs.get(key, []), sessions.get(key, []), checkins.get(key, []))
            for r in look["results"]:
                if r["metric"] != RATING:
                    known = measured.setdefault(r["metric"].casefold(), {"metric": r["metric"], "unit": r["unit"], "count": 0})
                    known["count"] += 1
            timing, notes, pic = look["timing"], look["notes"], look["picture"]
            way = pic["direction"] if pic else None
            team.append({
                "id": a["id"], "name": a["name"], "sport": a.get("sport") or "",
                "group": _GROUPS[way] if way else "none",
                "lean": pic["lean"] if pic else 0,
                "level": pic["level"] if pic else "unknown",
                "title": pic["title"] if pic else "",
                "text": pic["text"] if pic else "",
                "headline": " ".join(p["text"] for p in (notes, timing) if p),
                "points": (notes or timing or {"points": []})["points"],
            })
        team.sort(key=lambda t: (-abs(t["lean"]), t["name"].casefold()))
        return {"team": team, "measured": sorted(measured.values(), key=lambda m: -m["count"])}
    except Exception as e:
        log.error("GET /performance failed: %s", e)
        raise HTTPException(status_code=500, detail="Performance didn't load. Try again.")


@router.get("/{athlete_name}")
def get_performance(request: Request, athlete_name: str, academy_id: str = Query(...), view: str = "coach"):
    name = athlete_name.strip()
    # What the coach wrote is for the coach.
    view = view if me(request).role == COACH else "athlete"

    def rows(table):
        found = safe_query(
            lambda sb: sb.table(table).select("*")
            .eq("academy_id", academy_id).eq("athlete_name", name)
            .gte("created_at", _since(180))
            .order("created_at", desc=True).limit(400).execute()
        ).data or []
        return found[::-1]

    try:
        found = _look(rows("performance_logs"), rows("training_logs"), rows("checkins"), view == "athlete")
        found.pop("timing")
        found.pop("notes")
        return found
    except Exception as e:
        log.error("GET /performance/%s failed: %s", name, e)
        raise HTTPException(status_code=500, detail="Performance didn't load. Try again.")


def _measured(body: dict) -> tuple:
    """What was measured and its unit, once they make sense."""
    metric = " ".join(str(body.get("metric") or "").split())
    unit = str(body.get("unit") or "").strip()
    if not metric or len(metric) > 40 or metric.casefold() in (RATING.casefold(), NOTE.casefold()):
        raise HTTPException(status_code=422, detail="Say what was measured, such as 500 m.")
    if unit not in UNITS:
        raise HTTPException(status_code=422, detail="Choose a unit.")
    return metric, unit


def _value(raw) -> float:
    try:
        value = float(raw)
    except (TypeError, ValueError):
        value = -1
    if not 0 < value < 100000:
        raise HTTPException(status_code=422, detail="Enter the result as a number.")
    return value


@router.post("/squad")
@limiter.limit("30/minute")
def add_squad_results(request: Request, body: dict, academy_id: str = Query(...)):
    """One thing measured for many athletes at once. All of them are saved, or none."""
    require_active_trial(academy_id)
    metric, unit = _measured(body)
    given = body.get("results")
    if not isinstance(given, list) or not given or len(given) > 300:
        raise HTTPException(status_code=422, detail="Enter at least one result.")
    rows = []
    for r in given:
        name = str((r or {}).get("athlete_name") or "").strip()
        if not name:
            raise HTTPException(status_code=422, detail="Choose an athlete.")
        rows.append({"academy_id": academy_id, "athlete_name": name, "metric": metric, "value": _value(r.get("value")),
                     "unit": unit, "lower_is_better": unit in _LOWER})
    try:
        saved = safe_query(lambda sb: sb.table("performance_logs").insert(rows).execute().data)
        return {"saved": len(saved)}
    except Exception as e:
        log.error("POST /performance/squad failed: %s", e)
        raise HTTPException(status_code=500, detail="Could not save those results. Try again.")


@router.post("")
@limiter.limit("60/minute")
def add_result(request: Request, body: dict, academy_id: str = Query(...)):
    require_active_trial(academy_id)
    name = str(body.get("athlete_name") or "").strip()
    if not name:
        raise HTTPException(status_code=422, detail="Choose an athlete.")
    metric, unit = _measured(body)
    value = _value(body.get("value"))
    try:
        saved = safe_query(lambda sb: sb.table("performance_logs").insert({
            "academy_id": academy_id, "athlete_name": name, "metric": metric, "value": value,
            "unit": unit, "lower_is_better": unit in _LOWER,
        }).execute().data)
        return saved[0]
    except Exception as e:
        log.error("POST /performance failed: %s", e)
        raise HTTPException(status_code=500, detail="Could not save that result. Try again.")


@router.delete("/{result_id}")
def remove_result(result_id: str, academy_id: str = Query(...)):
    try:
        safe_query(lambda sb: sb.table("performance_logs").delete()
                   .eq("id", result_id).eq("academy_id", academy_id).execute())
        return {"ok": True}
    except Exception as e:
        log.error("DELETE /performance/%s failed: %s", result_id, e)
        raise HTTPException(status_code=500, detail="Could not remove that result. Try again.")
