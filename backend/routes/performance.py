"""How an athlete's results have changed over time, from what the coach logs.

Two kinds of result share one table: how well the coach thought they trained
(out of 5, asked while logging a session) and anything measured, such as a
500 m time or a squat.
"""
import logging
from datetime import date, datetime, timedelta, timezone

from fastapi import APIRouter, HTTPException, Query, Request

from db import safe_query
from limiter import limiter
from trial import require_active_trial

router = APIRouter()
log = logging.getLogger(__name__)

RATING = "Coach rating"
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


@router.get("/{athlete_name}")
def get_performance(athlete_name: str, academy_id: str = Query(...)):
    name = athlete_name.strip()
    since = (datetime.now(timezone.utc) - timedelta(days=180)).isoformat()

    def rows(table):
        found = safe_query(
            lambda sb: sb.table(table).select("*")
            .eq("academy_id", academy_id).eq("athlete_name", name)
            .gte("created_at", since)
            .order("created_at", desc=True).limit(400).execute()
        ).data or []
        return found[::-1]

    try:
        by_metric: dict = {}
        for r in rows("performance_logs"):
            by_metric.setdefault(r["metric"].strip().casefold(), []).append(r)
        results = [trend(r) for r in by_metric.values()]
        # The coach's own rating first, then whatever was measured last.
        results.sort(key=lambda t: t["points"][-1]["date"], reverse=True)
        results.sort(key=lambda t: t["metric"] != RATING)
        return {"results": results, "weeks": weeks_of(rows("training_logs"), datetime.now(_IST).date())}
    except Exception as e:
        log.error("GET /performance/%s failed: %s", name, e)
        raise HTTPException(status_code=500, detail="Performance didn't load. Try again.")


@router.post("")
@limiter.limit("60/minute")
def add_result(request: Request, body: dict, academy_id: str = Query(...)):
    require_active_trial(academy_id)
    name = str(body.get("athlete_name") or "").strip()
    metric = " ".join(str(body.get("metric") or "").split())
    unit = str(body.get("unit") or "").strip()
    if not name:
        raise HTTPException(status_code=422, detail="Choose an athlete.")
    if not metric or len(metric) > 40 or metric.casefold() == RATING.casefold():
        raise HTTPException(status_code=422, detail="Say what was measured, such as 500 m.")
    if unit not in UNITS:
        raise HTTPException(status_code=422, detail="Choose a unit.")
    try:
        value = float(body.get("value"))
    except (TypeError, ValueError):
        value = -1
    if not 0 < value < 100000:
        raise HTTPException(status_code=422, detail="Enter the result as a number.")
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
