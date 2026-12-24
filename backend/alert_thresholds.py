"""Thresholds shared by dashboard scoring and coach alerts."""
from datetime import datetime, timedelta, timezone

READINESS_ALERT_BELOW = 60
READINESS_RED_BELOW = 45
INJURY_YELLOW_AT = 40
INJURY_RED_AT = 70


def injury_level(score):
    if score is None:
        return "unknown"
    return "red" if score >= INJURY_RED_AT else "yellow" if score >= INJURY_YELLOW_AT else "green"



def ready_level(score):
    """The colour of a ready to train score. The app (verdict.dart) and the website (risk.js) use the same steps."""
    if score is None:
        return "unknown"
    return "green" if score >= READINESS_ALERT_BELOW else "yellow" if score >= READINESS_RED_BELOW else "red"


def worst_level(*levels):
    return next((c for c in ("red", "yellow", "green") if c in levels), "unknown")


LOAD_LOW = 0.8
LOAD_CAUTION = 1.3
LOAD_HIGH = 1.5

VERY_SORE_AT = 7
VERY_SORE_DAYS = 3
_IST = timezone(timedelta(hours=5, minutes=30))


def very_sore_run(checkins, now=None):
    """Very sore on each of the last three days they checked in, all in the past week.

    The rest of the score compares athletes with their own usual, so for
    somebody who is always sore, being sore stops counting. This does not.
    """
    now = now or datetime.now(timezone.utc)
    by_day = {}
    for c in checkins:
        try:
            at = datetime.fromisoformat(str(c["created_at"]).replace("Z", "+00:00"))
        except (KeyError, ValueError):
            continue
        if at.tzinfo is None:
            at = at.replace(tzinfo=timezone.utc)
        if c.get("soreness") is None or now - at > timedelta(days=7):
            continue
        day = at.astimezone(_IST).date()
        # The last answer of a day is the one that counts.
        if day not in by_day or at > by_day[day][0]:
            by_day[day] = (at, c["soreness"])
    last = [by_day[d][1] for d in sorted(by_day, reverse=True)[:VERY_SORE_DAYS]]
    return len(last) == VERY_SORE_DAYS and all(s >= VERY_SORE_AT for s in last)
