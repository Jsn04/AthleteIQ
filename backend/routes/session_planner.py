import asyncio
import json
import logging
from datetime import datetime, timezone, date

from fastapi import APIRouter, HTTPException

from db import safe_query
from llm import call_llm, RATE_LIMIT_MSG
from trial import require_active_trial
import speed_plan

router = APIRouter()
log = logging.getLogger(__name__)


def check_trial_access(academy_id: str):
    """Returns (allowed: bool, reason: str)."""
    result = safe_query(
        lambda sb: sb.table("academies")
        .select("plan, trial_ends_at")
        .eq("id", academy_id)
        .execute().data
    )
    if not result:
        return False, "Academy not found"
    academy = result[0]
    if academy["plan"] == "paid":
        return True, "ok"
    trial_ends_at = academy.get("trial_ends_at")
    if not trial_ends_at:
        return False, "Trial not configured. Contact support."
    expiry = datetime.fromisoformat(trial_ends_at.replace("Z", "+00:00"))
    if datetime.now(timezone.utc) > expiry:
        return False, "Your 14-day trial has expired. Upgrade to continue."
    return True, "ok"


# ─── Hardcoded recovery plan ──────────────────────────────────────────────────

def hardcoded_recovery_plan(sport: str, squad_size: int):
    return {
        "session_title": "Full Squad Recovery Session",
        "coach_note": "The squad's ready to train score is very low today. "
                      "High intensity training will increase injury risk. "
                      "Focus entirely on recovery and mental work.",
        "intensity_level": "Recovery",
        "warning": "Average ready to train score below 45 — "
                   "AI plan skipped. Recovery session auto-assigned.",
        "blocks": [
            {
                "name": "Light Activation",
                "duration_min": 10,
                "objective": "Get blood flowing without taxing the body",
                "drills": [
                    {
                        "name": "Easy jog + dynamic stretching",
                        "duration_min": 10,
                        "setup": "Full squad, single file, light pace around court/field",
                        "coaching_cue": "Breathing should be fully conversational throughout"
                    }
                ]
            },
            {
                "name": "Skill Walkthrough (No Intensity)",
                "duration_min": 20,
                "objective": "Reinforce technique at low effort — muscle memory only",
                "drills": [
                    {
                        "name": "Shadow drills / slow technique repetitions",
                        "duration_min": 20,
                        "setup": "Pairs or solo, sport-specific movement patterns at 40% pace",
                        "coaching_cue": "Focus on form only. Correct movement, not speed or power today."
                    }
                ]
            },
            {
                "name": "Mental Performance",
                "duration_min": 10,
                "objective": "Reset mentally — use the AthleteIQ mental tools",
                "drills": [
                    {
                        "name": "Guided breathing + visualisation",
                        "duration_min": 10,
                        "setup": "Seated or lying, quiet space, coach leads or uses app audio",
                        "coaching_cue": "This is training too. Champions recover as hard as they compete."
                    }
                ]
            },
            {
                "name": "Cooldown",
                "duration_min": 10,
                "objective": "Full body passive stretch",
                "drills": [
                    {
                        "name": "Static stretching circuit",
                        "duration_min": 10,
                        "setup": "Coach-led, hold each stretch 30 seconds",
                        "coaching_cue": "No bouncing. Breathe into each stretch."
                    }
                ]
            }
        ],
        "modifications": []
    }


# ─── Process squad data ───────────────────────────────────────────────────────

def process_squad_data(athletes: list, recent_sessions: list, sport: str, age_group: str):
    if not athletes:
        return None

    # Somebody who hasn't checked in today is not a 50.
    known = [a for a in athletes if a.get("readiness") is not None]
    avg_readiness = round(sum(a["readiness"] for a in known) / len(known)) if known else 60

    flagged = []
    for a in known:
        r = a["readiness"]
        acwr = a.get("acwr_status", "Optimal")
        name = a.get("name", "Unknown")

        if r < 45 or acwr == "High Risk":
            flagged.append({"athlete_name": name, "readiness": r, "acwr_status": acwr, "flag": "REST"})
        elif r < 60 or acwr == "Caution":
            flagged.append({"athlete_name": name, "readiness": r, "acwr_status": acwr, "flag": "MODIFIED"})
        elif r >= 85 and acwr == "Optimal":
            flagged.append({"athlete_name": name, "readiness": r, "acwr_status": acwr, "flag": "PUSH"})

    return {
        "sport": sport,
        "age_group": age_group,
        "squad_size": len(athletes),
        "avg_readiness": avg_readiness,
        "recent_sessions": recent_sessions,
        "flagged_athletes": flagged
    }


# ─── Build Groq prompt (gym) ──────────────────────────────────────────────────

def build_gym_session_prompt(coach_input: dict, squad: dict) -> str:
    members = squad.get("squad_size", 0)
    avg_readiness = squad.get("avg_readiness", 50)
    muscle_targets = coach_input.get("specific_area") or "Not specified"
    focus = coach_input.get("focus", "Strength")
    duration = coach_input.get("duration", 60)
    session_type = "1-to-1 personal training session" if members <= 1 else f"small group session ({members} members)"

    flagged_lines = []
    for f in squad.get("flagged_athletes", []):
        flagged_lines.append(
            f"- {f['athlete_name']}: ready to train score {f['readiness']}, flag {f['flag']}"
        )
    flagged_text = "\n".join(flagged_lines) if flagged_lines else "None — all members cleared"

    return f"""You are an expert gym coach and personal trainer.
Generate a complete structured gym workout plan for a {session_type}.

SESSION CONTEXT:
- Session Type: {session_type}
- Average Ready To Train Score Today: {avg_readiness}/100
- Session Focus: {focus}
- Duration: {duration} minutes
- Target Muscle Groups: {muscle_targets}

MEMBER STATUS:
{flagged_text}

RULES:
- REST members: light mobility or active recovery only, no loading
- MODIFIED members: reduce weight/intensity by 30-40%, skip high-impact exercises
- PUSH members: can handle extra sets or progressive overload
- Structure the plan into warm-up, main blocks, and cooldown
- Keep total block durations equal to session duration exactly
- All exercises should be doable in a standard gym (barbells, dumbbells, cables, bodyweight)

Return ONLY raw JSON. No markdown. No explanation. This exact structure:
{{
  "session_title": "",
  "coach_note": "",
  "intensity_level": "",
  "warning": "",
  "blocks": [
    {{
      "name": "",
      "duration_min": 0,
      "objective": "",
      "drills": [
        {{
          "name": "",
          "duration_min": 0,
          "setup": "",
          "coaching_cue": ""
        }}
      ]
    }}
  ],
  "modifications": [
    {{
      "athlete_name": "",
      "flag": "",
      "modification": ""
    }}
  ]
}}"""


# ─── Build Groq prompt ────────────────────────────────────────────────────────

def build_session_prompt(coach_input: dict, squad: dict) -> str:
    if squad["flagged_athletes"]:
        lines = []
        for f in squad["flagged_athletes"]:
            lines.append(
                f"- {f['athlete_name']}: ready to train score {f['readiness']}, "
                f"ACWR {f['acwr_status']}, flag {f['flag']}"
            )
        flagged_text = "\n".join(lines)
    else:
        flagged_text = "None — full squad cleared for normal training"

    recent = "\n".join(f"  - {s}" for s in squad["recent_sessions"]) if squad["recent_sessions"] else "  - No recent sessions logged"

    return f"""You are a professional sports performance coach.
Generate a complete structured training session plan.

SQUAD:
- Sport: {squad['sport']}
- Age Group: {squad['age_group']}
- Squad Size: {squad['squad_size']}
- Avg Ready To Train Score Today: {squad['avg_readiness']}/100
- Recent Sessions:
{recent}

COACH INPUT:
- Focus: {coach_input['focus']}
- Duration: {coach_input['duration']} minutes
- Specific Area: {coach_input.get('specific_area') or 'None'}
- Match Proximity: {coach_input['match_proximity']}

FLAGGED ATHLETES:
{flagged_text}

RULES:
- match_today: activation + walkthrough only, zero high intensity
- match_tomorrow: reduce intensity 40%, no contact drills
- match_3plus: normal plan
- no_match: normal plan
- REST athletes: assign sideline only (video review or mental work)
- MODIFIED athletes: lighter version of each block
- PUSH athletes: note they can handle extra load
- Keep total block durations equal to session duration exactly
- Produce between 3 and 5 blocks: a warm-up, two or three main blocks, and a
  cool-down. Each block needs at least two drills.

Return ONLY raw JSON. No markdown. No explanation. This exact structure:
{{
  "session_title": "",
  "coach_note": "",
  "intensity_level": "",
  "warning": "",
  "blocks": [
    {{
      "name": "",
      "duration_min": 0,
      "objective": "",
      "drills": [
        {{
          "name": "",
          "duration_min": 0,
          "setup": "",
          "coaching_cue": ""
        }}
      ]
    }}
  ],
  "modifications": [
    {{
      "athlete_name": "",
      "flag": "",
      "modification": ""
    }}
  ]
}}"""


# ─── Fetch squad data ─────────────────────────────────────────────────────────

def fetch_squad_data(academy_id: str):
    athletes_res = safe_query(lambda sb: sb.table("athletes")
        .select("id, name, sport")
        .eq("academy_id", academy_id)
        .eq("is_deleted", False)
        .execute()
    )

    athletes = athletes_res.data
    sports = [a.get("sport") for a in athletes if a.get("sport")]
    sport = max(set(sports), key=sports.count) if sports else "General"

    today = date.today().isoformat()
    try:
        checkins_res = safe_query(lambda sb: sb.table("checkins")
            .select("athlete_name, energy, sleep, soreness, mood")
            .eq("academy_id", academy_id)
            .gte("created_at", today)
            .execute()
        )

        checkin_map = {}
        for c in checkins_res.data:
            name = (c.get("athlete_name") or "").lower().strip()
            energy   = c.get("energy", 5) or 5
            sleep    = c.get("sleep", 5) or 5
            soreness = c.get("soreness", 5) or 5
            mood     = c.get("mood", 5) or 5
            score = round(((energy + sleep + (10 - soreness) + mood) / 40) * 100)
            checkin_map[name] = score
    except Exception:
        checkin_map = {}

    for a in athletes:
        key = (a.get("name") or "").lower().strip()
        a["readiness"] = checkin_map.get(key)
        a["acwr_status"] = "Optimal"

    try:
        sessions_res = safe_query(lambda sb: sb.table("training_logs")
            .select("*")
            .eq("academy_id", academy_id)
            .order("created_at", desc=True)
            .limit(3)
            .execute()
        )

        recent = []
        for s in sessions_res.data:
            recent.append(
                f"{s.get('session_type') or s.get('type') or 'Session'}, "
                f"{s.get('duration', 0)}min, "
                f"intensity {s.get('intensity') or s.get('avg_intensity') or 0}"
            )
    except Exception:
        recent = []

    return {"sport": sport, "age_group": "Senior", "athletes": athletes, "recent_sessions": recent}


# ─── Rate limit check ─────────────────────────────────────────────────────────

def check_rate_limit(coach_id: str):
    now = datetime.now(timezone.utc)

    result = safe_query(lambda sb: sb.table("session_plans")
        .select("created_at")
        .eq("coach_id", coach_id)
        .order("created_at", desc=True)
        .limit(1)
        .execute()
    )

    if result.data:
        last = datetime.fromisoformat(result.data[0]["created_at"].replace("Z", "+00:00"))
        diff = (now - last).total_seconds()
        if diff < 120:
            return False, int(120 - diff)

    return True, 0


# ─── Save plan ────────────────────────────────────────────────────────────────

def save_plan(coach_id: str, academy_id: str, coach_input: dict, plan: dict):
    safe_query(lambda sb: sb.table("session_plans").insert({
        "coach_id":      coach_id,
        "academy_id":    academy_id,
        "coach_input":   coach_input,
        "generated_plan": plan,
        "created_at":    datetime.now(timezone.utc).isoformat()
    }).execute())


# ─── Main route ───────────────────────────────────────────────────────────────

@router.post("/generate")
async def generate_session_plan(payload: dict):
    require_active_trial(payload.get("academy_id"))

    academy_id  = payload.get("academy_id")
    coach_input = payload.get("coach_input")
    coach_id    = payload.get("coach_id") or f"coach_{academy_id}"

    if not all([academy_id, coach_input]):
        return {"status": "error", "message": "Missing required fields"}

    speed = None
    if coach_input.get("speed_skating") is not None:
        speed = speed_plan.clean(coach_input["speed_skating"])
        if not speed or (speed["parts"] != ["off"] and coach_input.get("duration") not in speed_plan.DURATIONS):
            return {"status": "error", "message": "Pick what to work on, a level and a duration"}

    if speed:
        required = ["match_proximity"]
    elif coach_input.get("academy_type") == "gym":
        required = ["focus", "duration"]
    else:
        required = ["focus", "duration", "match_proximity"]
    for f in required:
        if f not in coach_input:
            return {"status": "error", "message": f"Missing coach_input field: {f}"}

    # ← Trial gate — checked before anything else
    allowed, reason = await asyncio.to_thread(check_trial_access, academy_id)
    if not allowed:
        return {"status": "trial_expired", "message": reason}

    # Rate limit. It protects the AI, which a speed skating plan does not use.
    allowed, wait_seconds = (True, 0) if speed else await asyncio.to_thread(check_rate_limit, coach_id)
    if not allowed:
        return {"status": "rate_limited", "message": f"Please wait {wait_seconds} seconds before generating again"}

    raw = await asyncio.to_thread(fetch_squad_data, academy_id)

    # Gym 1-to-1: filter squad to only selected members when trainer specifies them
    member_names = coach_input.get("member_names")
    if member_names and isinstance(member_names, list):
        normalised = {n.lower().strip() for n in member_names}
        raw["athletes"] = [a for a in raw["athletes"] if (a.get("name") or "").lower().strip() in normalised]

    if speed:
        skaters = [a for a in raw["athletes"] if (a.get("sport") or "").lower().strip() == "skating"]
        raw["athletes"], raw["sport"] = skaters or raw["athletes"], "Skating"

    squad = process_squad_data(raw["athletes"], raw["recent_sessions"], raw["sport"], raw["age_group"])

    if not squad:
        return {"status": "error", "message": "No athletes found for this academy"}

    if squad["avg_readiness"] < 45:
        plan = hardcoded_recovery_plan(squad["sport"], squad["squad_size"])
        await asyncio.to_thread(save_plan, coach_id, academy_id, coach_input, plan)
        return {"status": "success", "plan": plan, "source": "hardcoded"}

    if speed:
        plan = speed_plan.build(speed, coach_input.get("duration"), coach_input["match_proximity"], squad["flagged_athletes"])
        await asyncio.to_thread(save_plan, coach_id, academy_id, coach_input, plan)
        return {"status": "success", "plan": plan, "source": "drills"}

    if coach_input.get("academy_type") == "gym":
        prompt = build_gym_session_prompt(coach_input, squad)
    else:
        prompt = build_session_prompt(coach_input, squad)
    # Go through the shared client, which carries the configured model, the
    # timeout and the rate-limit handling. This built its own Groq client
    # pinned to llama-3.3-70b-versatile, which has since been decommissioned:
    # every call raised and the endpoint returned a 500 rather than a plan.
    # 1200 tokens was not enough headroom: the reasoning budget comes out of
    # the same allowance, so a full plan came back cut off mid-object and
    # failed to parse. json_mode makes Groq guarantee the shape.
    raw_text = await call_llm(prompt, max_tokens=2500, temperature=0.3,
                              timeout=35, json_mode=True)

    # The shared client swallows a rate limit into a sentence for the coach.
    # It is not JSON and must not be parsed as a malformed plan.
    if raw_text.strip() == RATE_LIMIT_MSG:
        return {"status": "rate_limited", "message": RATE_LIMIT_MSG}
    clean = raw_text.replace("```json", "").replace("```", "").strip()

    try:
        plan = json.loads(clean)
    except json.JSONDecodeError:
        try:
            start = clean.index("{")
            end = clean.rindex("}") + 1
            plan = json.loads(clean[start:end])
        except (ValueError, json.JSONDecodeError):
            # Log it. Without this the only symptom a coach reports is "it
            # said try again", which says nothing about what broke.
            log.error("session planner got unparseable output: %r", clean[:500])
            return {"status": "error", "message": "AI returned malformed response. Please try again."}

    await asyncio.to_thread(save_plan, coach_id, academy_id, coach_input, plan)
    return {"status": "success", "plan": plan, "source": "groq"}


# ─── Speed skating: a whole week, and another drill ──────────────────────────

@router.post("/week")
async def generate_week(payload: dict):
    """Monday to Sunday from our own drills, with off-skate training twice."""
    require_active_trial(payload.get("academy_id"))
    academy_id = payload.get("academy_id")
    choice = speed_plan.clean_week(payload.get("coach_input"))
    if not academy_id or not choice:
        return {"status": "error", "message": "Pick what to work on, your skating days and two off-skate days"}
    allowed, reason = await asyncio.to_thread(check_trial_access, academy_id)
    if not allowed:
        return {"status": "trial_expired", "message": reason}
    week = speed_plan.build_week(choice)
    await asyncio.to_thread(save_plan, payload.get("coach_id") or f"coach_{academy_id}", academy_id, {"week": choice}, week)
    return {"status": "success", "week": week}


@router.post("/swap")
async def swap_drill(payload: dict):
    """Another drill in place of one the coach does not want."""
    used = payload.get("used")
    drill = speed_plan.swap(payload.get("lesson"), payload.get("level"), payload.get("minutes"), used if isinstance(used, list) else [])
    if not drill:
        return {"status": "error", "message": "There is no other drill like this one that fits"}
    return {"status": "success", "drill": drill}
