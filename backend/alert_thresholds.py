"""Thresholds shared by dashboard scoring and coach alerts."""

READINESS_ALERT_BELOW = 60
INJURY_YELLOW_AT = 40
INJURY_RED_AT = 70


def injury_level(score):
    if score is None:
        return "unknown"
    return "red" if score >= INJURY_RED_AT else "yellow" if score >= INJURY_YELLOW_AT else "green"

LOAD_LOW = 0.8
LOAD_CAUTION = 1.3
LOAD_HIGH = 1.5
