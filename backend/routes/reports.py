import asyncio
import json
import logging
from datetime import datetime, timezone, date, timedelta
from fastapi import APIRouter, HTTPException, Request

from access import me
from db import safe_query
from passes import COACH
from profiles import same_name
from llm import call_llm
import s3_utils

router = APIRouter()
log = logging.getLogger(__name__)


NO_SUMMARY = "Energy data collected for this week. See numbers above for details."


def last_of_each_day(checkins: list) -> list:
    """One check-in a day, oldest first. Somebody who answers twice has changed their answer."""
    days = {}
    for c in sorted(checkins, key=lambda c: c["created_at"]):
        days[c["created_at"][:10]] = c
    return list(days.values())


def get_week_start(d: date = None) -> date:
    d = d or date.today()
    return d - timedelta(days=d.weekday())



def training_load(rows: list, now=None) -> dict:
    """The training load ratio, the same one the dashboard shows."""
    from routes.ai import calculate_readiness
    m = calculate_readiness(rows, [], now=now)
    if not m["has_acwr"]:
        return {"acwr": 0.0, "acute_load": m["acute_load"], "chronic_load": 0, "risk_tier": "No Data"}
    return {"acwr": m["acwr"], "acute_load": m["acute_load"],
            "chronic_load": round(m["chronic_load"] / 4), "risk_tier": m["risk_tier"]}


def week_verdict(average: float, change: float, last: float) -> str:
    """How the week went, from scores out of 10."""
    if last and change >= 1.5:
        return "Much better than last week"
    if last and change >= 0.5:
        return "Doing better than last week"
    if average and average < 4.5:
        return "Still low, needs attention" if last and last < 4.5 else "Low this week, needs attention"
    if not last or change > -0.5:
        return "About the same as last week" if last else "First week of check-ins"
    return "Slightly below last week" if change > -1.5 else "Needs attention this week"


def _timed_results(athlete_name: str, academy_id: str) -> str:
    """How their times have moved, in one line for a parent. Blank until there are two."""
    try:
        since = (datetime.now(timezone.utc) - timedelta(days=180)).isoformat()
        rows = safe_query(lambda sb: sb.table("performance_logs").select("*")
                          .eq("athlete_name", athlete_name).eq("academy_id", academy_id)
                          .gte("created_at", since).order("created_at").limit(400).execute()).data or []
        from routes.performance import NOTE, timing_part, trend
        by_metric: dict = {}
        for r in rows:
            if r["metric"] != NOTE:
                by_metric.setdefault(r["metric"].strip().casefold(), []).append(r)
        part = timing_part([trend(r) for r in by_metric.values()], False)
        return part["text"] if part else ""
    except Exception as e:
        log.warning("results left out of the report: %s", e)
        return ""


async def build_report(athlete_name: str, academy_id: str, week_start: date, day: int = 7) -> dict:
    week_end = week_start + timedelta(days=6)
    week_start_str = week_start.isoformat()
    week_end_str = week_end.isoformat()

    # fetch last week dates for delta
    last_week_start = (week_start - timedelta(days=7)).isoformat()
    last_week_end = (week_start - timedelta(days=1)).isoformat()

    # --- fetch all data in parallel ---
    (
        checkins_res, training_res, gym_sessions_res, injuries_res,
        attendance_res, last_checkins_res, month_res, results_res
    ) = await asyncio.gather(
        asyncio.to_thread(lambda: safe_query(lambda sb: sb.table("checkins").select("*")
            .eq("athlete_name", athlete_name).eq("academy_id", academy_id)
            .is_("logged_by", "null")
            .gte("created_at", week_start_str).lte("created_at", week_end_str + "T23:59:59")
            .order("created_at", desc=False).execute())),
        asyncio.to_thread(lambda: safe_query(lambda sb: sb.table("training_logs").select("*")
            .eq("athlete_name", athlete_name).eq("academy_id", academy_id)
            .gte("created_at", week_start_str).lte("created_at", week_end_str + "T23:59:59")
            .order("created_at", desc=False).execute())),
        # Gym academies log sessions into `checkins` (logged_by='trainer'), not
        # `training_logs`, so they have to be counted from there instead.
        asyncio.to_thread(lambda: safe_query(lambda sb: sb.table("checkins").select("*")
            .eq("athlete_name", athlete_name).eq("academy_id", academy_id)
            .eq("logged_by", "trainer")
            .gte("created_at", week_start_str).lte("created_at", week_end_str + "T23:59:59")
            .order("created_at", desc=False).execute())),
        asyncio.to_thread(lambda: safe_query(lambda sb: sb.table("injury_logs").select("*")
            .eq("athlete_name", athlete_name).eq("academy_id", academy_id)
            .in_("status", ["active", "recovering"]).execute())),
        asyncio.to_thread(lambda: safe_query(lambda sb: sb.table("attendance_logs").select("*")
            .eq("athlete_name", athlete_name).eq("academy_id", academy_id)
            .gte("date", week_start_str).lte("date", week_end_str)
            .order("date", desc=False).execute())),
        asyncio.to_thread(lambda: safe_query(lambda sb: sb.table("checkins").select("*")
            .eq("athlete_name", athlete_name).eq("academy_id", academy_id)
            .is_("logged_by", "null")
            .gte("created_at", last_week_start).lte("created_at", last_week_end + "T23:59:59")
            .execute())),
        # The load is this week against the last four, so it needs all of them.
        asyncio.to_thread(lambda: safe_query(lambda sb: sb.table("training_logs").select("*")
            .eq("athlete_name", athlete_name).eq("academy_id", academy_id)
            .order("created_at", desc=True).limit(60).execute())),
        asyncio.to_thread(lambda: _timed_results(athlete_name, academy_id)),
    )

    checkins = last_of_each_day(checkins_res.data or [])
    training = training_res.data or []
    gym_sessions = gym_sessions_res.data or []
    # A gym academy writes no training_logs, so fall back to its trainer sessions
    # wherever the report counts "sessions this week".
    if not training and gym_sessions:
        training = [{
            "created_at": g["created_at"],
            "duration":   g.get("session_duration"),
            "rpe":        None,
            "intensity":  g.get("intensity"),
            "coach_notes": g.get("notes"),
        } for g in gym_sessions]
    injuries = injuries_res.data or []
    attendance = attendance_res.data or []
    last_checkins = last_of_each_day(last_checkins_res.data or [])

    # --- compute numbers ---
    acwr_data = training_load(month_res.data or [])

    readiness_scores = []
    for c in checkins:
        r = round((c["energy"] + c["sleep"] + (10 - c["soreness"]) + c["mood"]) / 4, 1)
        readiness_scores.append({
            "date": c["created_at"][:10],
            "score": r,
            "energy": c["energy"],
            "sleep": c["sleep"],
            "soreness": c["soreness"],
            "mood": c["mood"],
        })

    avg_readiness = round(sum(r["score"] for r in readiness_scores) / len(readiness_scores), 1) if readiness_scores else 0

    last_avg = 0
    if last_checkins:
        last_scores = [(c["energy"] + c["sleep"] + (10 - c["soreness"]) + c["mood"]) / 4 for c in last_checkins]
        last_avg = round(sum(last_scores) / len(last_scores), 1)

    delta = round(avg_readiness - last_avg, 1)

    # attendance
    sessions_total = len(attendance) if attendance else len(training)
    sessions_present = len([a for a in attendance if a["status"] == "present"]) if attendance else len(training)
    attendance_pct = round((sessions_present / sessions_total * 100)) if sessions_total else 0

    attendance_by_day = {}
    for a in attendance:
        attendance_by_day[a["date"]] = a["status"]

    # sudden drop detection (20+ point single-day drop)
    flags = []
    for i in range(1, len(readiness_scores)):
        drop = readiness_scores[i - 1]["score"] - readiness_scores[i]["score"]
        if drop >= 2.0:  # on 10-point scale, 2 points = 20 points on 100-point scale
            flags.append({
                "type": "energy_drop",
                "date": readiness_scores[i]["date"],
                "from": round(readiness_scores[i - 1]["score"] * 10),
                "to": round(readiness_scores[i]["score"] * 10),
                "drop": round(drop * 10),
            })

    # deception flags
    deception_count = 0
    for t in training:
        matching_checkin = next((c for c in checkins if c["created_at"][:10] == t["created_at"][:10]), None)
        if matching_checkin:
            rpe = t.get("rpe") or 0
            energy = matching_checkin.get("energy") or 5
            if rpe - (10 - energy) >= 4:
                deception_count += 1

    # verdict
    verdict = week_verdict(avg_readiness, delta, last_avg)

    # --- build AI prompt ---
    readiness_text = "\n".join([
        f"- {r['date']}: Energy {r['energy']}, Sleep {r['sleep']}, Soreness {r['soreness']}, Mood {r['mood']} → Score {r['score']}/10"
        for r in readiness_scores
    ]) or "No check-in data this week"

    training_text = "\n".join([
        f"- {t['created_at'][:10]}: {t['intensity']} intensity, {t['duration']} mins, RPE {t.get('rpe','N/A')}/10"
        + (f" — Coach note: {t['coach_notes']}" if t.get("coach_notes") else "")
        for t in training
    ]) or "No training sessions logged"

    injury_text = "\n".join([
        f"- {inj['body_part']} {inj['injury_type']} ({inj['severity']}) — Status: {inj['status']}, Logged: {inj['date_occurred']}"
        for inj in injuries
    ]) or "No active injuries"

    flag_text = "\n".join([
        f"- Energy dropped from {f['from']} to {f['to']} on {f['date']} (drop of {f['drop']} points)"
        for f in flags
    ]) or "No sudden drops"

    so_far = "" if day >= 7 else (
        f" (this is day {day} of 7, so write about the week so far and what to do in the days left)")
    prompt = f"""You are a friendly sports coach writing a weekly report for both a coach and a parent. Use simple, clear language — no jargon. Parents should understand every word.

Athlete: {athlete_name}
Week: {week_start_str} to {week_end_str}{so_far}
Average energy score this week: {avg_readiness}/10 (last week: {last_avg}/10, change: {delta:+})
Sessions attended: {sessions_present}/{sessions_total} ({attendance_pct}%)
Training load: {acwr_data['risk_tier']} (ACWR: {acwr_data['acwr']})

Daily energy data:
{readiness_text}

Training sessions:
{training_text}

Injuries on record:
{injury_text}

Sudden energy drops this week:
{flag_text}

Deception flags this week: {deception_count}

Write your response in EXACTLY this JSON format and nothing else:
{{
  "trend_summary": "2 plain-English sentences explaining how the athlete's energy changed this week and why. Write as if explaining to a parent.",
  "next_steps": [
    {{
      "title": "short action title (max 8 words)",
      "description": "1-2 sentences. Simple language. Say WHO should do it — coach or parent or both.",
      "tag": "coach"
    }},
    {{
      "title": "short action title (max 8 words)",
      "description": "1-2 sentences. Simple language. Say WHO should do it — coach or parent or both.",
      "tag": "home"
    }},
    {{
      "title": "short action title (max 8 words)",
      "description": "1-2 sentences. Simple language. Say WHO should do it — coach or parent or both.",
      "tag": "both"
    }}
  ],
  "flag_descriptions": [
    "plain English explanation of the most important thing to watch next week (1 sentence)"
  ]
}}

Rules:
- next_steps must have exactly 3 items
- tags must be exactly: coach, home, both
- No markdown, no backticks, only valid JSON
- Language must be simple enough for a non-sports parent to understand
- If there are active injuries, one next_step must address them
- If deception_count > 1, one next_step must mention checking in honestly"""

    # Room for the whole answer, in a shape the provider guarantees.
    raw = await call_llm(prompt, max_tokens=1400, temperature=0.4, timeout=30, json_mode=True)

    # parse AI response
    try:
        clean = raw.strip()
        if clean.startswith("```"):
            clean = clean.split("```")[1]
            if clean.startswith("json"):
                clean = clean[4:]
        ai_data = json.loads(clean.strip())
    except Exception:
        ai_data = {
            "trend_summary": NO_SUMMARY,
            "next_steps": [
                {"title": "Review this week's training load", "description": "Coach to check if sessions were too hard or too easy based on the numbers.", "tag": "coach"},
                {"title": "Ensure good sleep before sessions", "description": "Parent to make sure the athlete sleeps 8+ hours before training days.", "tag": "home"},
                {"title": "Keep monitoring energy levels", "description": "Both coach and parent to watch for sudden drops in energy next week.", "tag": "both"},
            ],
            "flag_descriptions": ["Monitor energy levels closely next week."],
        }

    report_data = {
        "athlete_name": athlete_name,
        "academy_id": academy_id,
        "week_start": week_start_str,
        "week_end": week_end_str,
        "avg_readiness": avg_readiness,
        "last_avg_readiness": last_avg,
        "delta": delta,
        "verdict": verdict,
        "sessions_present": sessions_present,
        "sessions_total": sessions_total,
        "attendance_pct": attendance_pct,
        "attendance_by_day": attendance_by_day,
        "acwr": acwr_data["acwr"],
        "acwr_risk_tier": acwr_data["risk_tier"],
        "acute_load": acwr_data["acute_load"],
        "chronic_load": acwr_data["chronic_load"],
        "readiness_scores": readiness_scores,
        "injuries": injuries,
        "flags": flags,
        "deception_count": deception_count,
        "trend_summary": ai_data.get("trend_summary", ""),
        "next_steps": ai_data.get("next_steps", []),
        "flag_descriptions": ai_data.get("flag_descriptions", []),
        "performance": results_res,
    }

    return report_data


def _attach_pdf_url(report_data: dict) -> dict:
    """If the report has a stored S3 key, generate a fresh pre-signed URL."""
    s3_key = report_data.get("pdf_s3_key")
    if s3_key and s3_utils.s3_enabled():
        try:
            report_data = {**report_data, "pdf_url": s3_utils.presigned_url(s3_key)}
        except Exception:
            pass
    return report_data


@router.post("/weekly/{report_id}/pdf")
async def upload_report_pdf(report_id: str, request: Request, academy_id: str = ""):
    """Receive a PDF blob from the frontend, store it in S3, persist the key."""
    if not s3_utils.s3_enabled():
        raise HTTPException(status_code=503, detail="S3 not configured on this deployment.")

    pdf_bytes = await request.body()
    if not pdf_bytes:
        raise HTTPException(status_code=400, detail="Empty PDF body.")

    rec_res = await asyncio.to_thread(
        lambda: safe_query(lambda sb: sb.table("weekly_reports").select("*")
            .eq("id", report_id).execute())
    )
    if not rec_res or not rec_res.data:
        raise HTTPException(status_code=404, detail="Report not found.")

    rec = rec_res.data[0]
    report_data = rec.get("report_data") or {}
    who = me(request)
    whose = report_data.get("athlete_name") or rec.get("athlete_name")
    if str(rec.get("academy_id")) != who.academy_id or (who.role != COACH and not same_name(whose, who.name)):
        raise HTTPException(status_code=404, detail="Report not found.")
    athlete_name = report_data.get("athlete_name", "unknown").replace(" ", "_")
    week_start = report_data.get("week_start", "unknown")
    aid = who.academy_id

    s3_key = f"reports/{aid}/{athlete_name}/{week_start}.pdf"

    await asyncio.to_thread(lambda: s3_utils.upload_pdf(pdf_bytes, s3_key))

    report_data = {**report_data, "pdf_s3_key": s3_key}
    await asyncio.to_thread(
        lambda: safe_query(lambda sb: sb.table("weekly_reports")
            .update({"report_data": report_data})
            .eq("id", report_id)
            .execute())
    )

    pdf_url = s3_utils.presigned_url(s3_key)
    return {"pdf_url": pdf_url, "s3_key": s3_key}


# The week so far, kept for a while so that looking twice costs one answer.
_SO_FAR: dict = {}
_SO_FAR_MINUTES = 5


async def _week_so_far(athlete_name: str, academy_id: str, week_start: date, today: date) -> dict:
    """The report up to today, asked for before the week is over. Never stored."""
    now = datetime.now(timezone.utc)
    key = (academy_id, athlete_name.strip().lower(), today.isoformat())
    for old in [k for k, (at, _) in _SO_FAR.items() if now - at > timedelta(minutes=_SO_FAR_MINUTES)]:
        _SO_FAR.pop(old, None)
    if key not in _SO_FAR:
        day = today.weekday() + 1
        report = await build_report(athlete_name, academy_id, week_start, day)
        answer = {
            **report,
            "report_id": None,
            "coach_note": "",
            "generated_at": now.isoformat(),
            "already_existed": False,
            "week_in_progress": False,
            "so_far": {"day": day, "of": 7},
        }
        # Without the written part it is worth asking again straight away.
        if report["trend_summary"] == NO_SUMMARY:
            return answer
        _SO_FAR[key] = (now, answer)
    return _SO_FAR[key][1]


@router.get("/weekly/{athlete_name}")
async def get_weekly_report(athlete_name: str, academy_id: str = "", so_far: bool = False):
    if not academy_id:
        raise HTTPException(status_code=400, detail="academy_id required")

    today = date.today()
    week_start = get_week_start(today)
    week_end = week_start + timedelta(days=6)

    # Mon–Fri (weekday 0–4): week is still in progress.
    # Return a lightweight signal so the frontend can show the "check back" screen.
    # We never generate or cache a partial-week report — that data is incomplete
    # and would just sit stale until overwritten, burning tokens for nothing.
    if today.weekday() < 5 and so_far:
        return await _week_so_far(athlete_name, academy_id, week_start, today)
    if today.weekday() < 5:  # 5 = Saturday, 6 = Sunday
        days_remaining = week_end.weekday() - today.weekday() + 1  # days until Sunday incl.
        # quick data counts so the frontend can show "X sessions logged so far"
        checkins_count_res = await asyncio.to_thread(
            lambda: safe_query(lambda sb: sb.table("checkins").select("id", count="exact")
            .eq("athlete_name", athlete_name).eq("academy_id", academy_id)
            .is_("logged_by", "null")
            .gte("created_at", week_start.isoformat())
            .execute())
        )
        training_count_res = await asyncio.to_thread(
            lambda: safe_query(lambda sb: sb.table("training_logs").select("id", count="exact")
            .eq("athlete_name", athlete_name).eq("academy_id", academy_id)
            .gte("created_at", week_start.isoformat())
            .execute())
        )
        # Gym sessions are trainer-logged check-ins, not training_logs.
        gym_count_res = await asyncio.to_thread(
            lambda: safe_query(lambda sb: sb.table("checkins").select("id", count="exact")
            .eq("athlete_name", athlete_name).eq("academy_id", academy_id)
            .eq("logged_by", "trainer")
            .gte("created_at", week_start.isoformat())
            .execute())
        )
        return {
            "week_in_progress": True,
            "week_start": week_start.isoformat(),
            "week_end": week_end.isoformat(),
            "days_remaining": days_remaining,
            "checkins_so_far": checkins_count_res.count or 0,
            "sessions_so_far": (training_count_res.count or 0) or (gym_count_res.count or 0),
        }

    # Saturday or Sunday — generate/return the full week report.
    week_start_str = week_start.isoformat()

    existing = await asyncio.to_thread(
        lambda: safe_query(lambda sb: sb.table("weekly_reports").select("*")
        .eq("academy_id", academy_id)
        .eq("athlete_name", athlete_name)
        .eq("week_start", week_start_str)
        .execute())
    )

    if existing.data:
        rec = existing.data[0]
        # If the report was generated before Saturday (stale mid-week cache),
        # regenerate it with the full week's data.
        generated_at = rec.get("generated_at", "")
        generated_date = date.fromisoformat(generated_at[:10]) if generated_at else None
        saturday = week_start + timedelta(days=5)
        if generated_date and generated_date < saturday:
            # Stale report — regenerate and update in place
            report_data = await build_report(athlete_name, academy_id, week_start)
            await asyncio.to_thread(
                lambda: safe_query(lambda sb: sb.table("weekly_reports")
                .update({"report_data": report_data})
                .eq("id", rec["id"])
                .execute())
            )
            return {
                "report_id": rec["id"],
                "coach_note": rec["coach_note"],
                "generated_at": rec["generated_at"],
                "already_existed": True,
                "regenerated": True,
                "week_in_progress": False,
                **_attach_pdf_url(report_data),
            }
        return {
            "report_id": rec["id"],
            "coach_note": rec["coach_note"],
            "generated_at": rec["generated_at"],
            "already_existed": True,
            "week_in_progress": False,
            **_attach_pdf_url(rec["report_data"]),
        }

    # Generate fresh (first time hitting on weekend)
    report_data = await build_report(athlete_name, academy_id, week_start)

    saved = await asyncio.to_thread(
        lambda: safe_query(lambda sb: sb.table("weekly_reports").insert({
            "academy_id": academy_id,
            "athlete_name": athlete_name,
            "week_start": week_start_str,
            "report_data": report_data,
            "coach_note": "",
        }).execute())
    )

    rec = saved.data[0]
    return {
        "report_id": rec["id"],
        "coach_note": "",
        "generated_at": rec["generated_at"],
        "already_existed": False,
        "week_in_progress": False,
        **_attach_pdf_url(report_data),
    }


@router.patch("/weekly/{report_id}/note")
async def update_coach_note(request: Request, report_id: str, payload: dict):
    note = payload.get("coach_note", "")
    try:
        res = await asyncio.to_thread(
            lambda: safe_query(lambda sb: sb.table("weekly_reports")
            .update({"coach_note": note})
            .eq("id", report_id)
            .eq("academy_id", me(request).academy_id)
            .execute())
        )
        return res.data[0] if res.data else {}
    except Exception as e:
        log.error("PATCH /reports/weekly/%s/note failed: %s", report_id, e)
        raise HTTPException(status_code=500, detail="Could not save note.")
