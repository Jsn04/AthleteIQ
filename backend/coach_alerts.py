"""Best effort phone alerts for coaches and athletes, run after the write response."""
import logging
from datetime import datetime
from zoneinfo import ZoneInfo

from alert_thresholds import READINESS_ALERT_BELOW, INJURY_YELLOW_AT, INJURY_RED_AT, very_sore_run
from db import safe_query
from push_delivery import send_to_tokens

log = logging.getLogger(__name__)
IST = ZoneInfo("Asia/Kolkata")


def matching_tokens(devices, sport):
    sport = (sport or "").strip().casefold()
    return [
        d["token"] for d in devices
        if d.get("role") == "coach" and
        (not (d.get("coach_sport") or "").strip() or
         (d.get("coach_sport") or "").strip().casefold() == sport)
    ]


def _targets(academy_id, name):
    athlete = safe_query(lambda sb: sb.table("athletes").select("sport")
                         .eq("academy_id", academy_id).eq("name", name).limit(1).execute()).data or []
    devices = safe_query(lambda sb: sb.table("device_tokens").select("*")
                         .eq("academy_id", academy_id).execute()).data or []
    return matching_tokens(devices, athlete[0].get("sport") if athlete else None)


def alert_reasons(metrics, risk):
    if not metrics or metrics.get("risk_tier") == "No Data" or metrics.get("readiness") is None:
        return []
    reasons = []
    if metrics["readiness"] < READINESS_ALERT_BELOW:
        reasons.append("readiness")
    score = risk.get("injury_risk_score") if risk else None
    if score is not None and score >= INJURY_YELLOW_AT:
        reasons.append("risk_red" if score >= INJURY_RED_AT else "risk_yellow")
    return reasons


def _claim(academy_id, name, reason, day):
    name = name.strip().casefold()
    if reason == "risk_yellow":
        red = safe_query(lambda sb: sb.table("sent_coach_alerts").select("reason")
                         .eq("academy_id", academy_id).eq("athlete_name", name)
                         .eq("alert_day", day).eq("reason", "risk_red").limit(1).execute())
        if red.data:
            return False
    result = safe_query(lambda sb: sb.table("sent_coach_alerts").upsert({
        "academy_id": academy_id, "athlete_name": name,
        "alert_day": day, "reason": reason,
    }, on_conflict="academy_id,athlete_name,alert_day,reason", ignore_duplicates=True).execute())
    return bool(result.data)


def _release(academy_id, name, reasons, day):
    for reason in reasons:
        safe_query(lambda sb: sb.table("sent_coach_alerts").delete()
                   .eq("academy_id", academy_id).eq("athlete_name", name.strip().casefold())
                   .eq("alert_day", day).eq("reason", reason).execute())


def check_coach_alerts(academy_id, name):
    try:
        from routes.ai import calculate_readiness, score_injury_risk
        if not academy_id or not name:
            return
        def rows(table, limit, order="created_at", athlete_checkins=False):
            def query(sb):
                q = sb.table(table).select("*").eq("academy_id", academy_id).eq("athlete_name", name)
                if athlete_checkins:
                    q = q.is_("logged_by", "null")
                return q.order(order, desc=True).limit(limit).execute()
            return safe_query(query).data or []
        checkins = rows("checkins", 28, athlete_checkins=True)
        training = rows("training_logs", 28)
        vitals = rows("vitals", 7)
        if not checkins and not training:
            return
        metrics = calculate_readiness(training, checkins, vitals)
        risk = score_injury_risk(training, checkins, vitals, metrics)
        reasons = alert_reasons(metrics, risk)
        if not reasons:
            return
        tokens = _targets(academy_id, name)
        if not tokens:
            return
        day = datetime.now(IST).date().isoformat()
        fresh = [r for r in reasons if _claim(academy_id, name, r, day)]
        if not fresh:
            return
        parts = []
        if "readiness" in fresh:
            parts.append(f"Ready to train: {metrics['readiness']}/100 today.")
        if "risk_red" in fresh:
            parts.append("Injury risk is high.")
        elif "risk_yellow" in fresh:
            parts.append("Injury risk is raised.")
        if very_sore_run(checkins):
            parts.append("Very sore three check-ins in a row.")
        try:
            sent = send_to_tokens(tokens, f"{name} needs a look", " ".join(parts),
                                  {"type": "risk", "athlete_name": name}, "athlete_alerts")
        except Exception:
            _release(academy_id, name, fresh, day)
            raise
        if not sent:
            _release(academy_id, name, fresh, day)
    except Exception:
        log.warning("Coach risk alert could not be delivered", exc_info=True)


def message_coach(academy_id, name):
    try:
        tokens = _targets(academy_id, name)
        send_to_tokens(tokens, f"Message from {name}", "Open the conversation to read it.",
                       {"type": "message", "athlete_name": name}, "coach_messages")
    except Exception:
        log.warning("Coach message alert could not be delivered", exc_info=True)


def athlete_tokens(devices, name):
    """This athlete's own phones. Older ones were registered before there were roles."""
    who = " ".join((name or "").split()).casefold()
    return [
        d["token"] for d in devices
        if d.get("role", "athlete") == "athlete" and who and
        " ".join((d.get("athlete_name") or "").split()).casefold() == who
    ]


def message_athlete(academy_id, name):
    """Tells an athlete their coach has written. The words stay in the app, as a locked phone shows this to anybody."""
    try:
        devices = safe_query(lambda sb: sb.table("device_tokens").select("*").eq("academy_id", academy_id).execute()).data or []
        tokens = athlete_tokens(devices, name)
        if not tokens:
            return
        found = safe_query(lambda sb: sb.table("academies").select("academy_type").eq("id", academy_id).limit(1).execute()).data or [{}]
        staff = "trainer" if found[0].get("academy_type") == "gym" else "coach"
        send_to_tokens(tokens, f"Message from your {staff}", "Open the conversation to read it.",
                       {"type": "message", "athlete_name": name}, "coach_messages")
    except Exception:
        log.warning("Athlete message alert could not be delivered", exc_info=True)
