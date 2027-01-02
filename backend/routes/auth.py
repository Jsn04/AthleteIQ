import logging
import re
import secrets
from datetime import datetime, timezone, timedelta
from typing import Optional

import bcrypt
from fastapi import APIRouter, HTTPException, Request
from pydantic import BaseModel

import passes
from access import me
from db import safe_query
from limiter import limiter
from profiles import ProfileError, hash_password, password_ok, same_name

router = APIRouter()
log = logging.getLogger(__name__)


class AcademyRegisterRequest(BaseModel):
    name: str
    email: str
    password: str
    academy_type: str = 'sport'


class AcademyLoginRequest(BaseModel):
    email: str
    password: str




@router.get("/founding-status")
def founding_status():
    """Public — real academy/athlete counts for the landing page.
    Never raises: the landing page must render even if the DB is unreachable."""
    try:
        academies = safe_query(
            lambda sb: sb.table("academies").select("id").execute().data
        )
        athletes = safe_query(
            lambda sb: sb.table("athletes").select("id").eq("is_deleted", False).execute().data
        )
        total_academies = len(academies or [])
        total_athletes = len(athletes or [])
        return {
            "total_academies": total_academies,
            "total_athletes":  total_athletes,
        }
    except Exception as e:
        log.error("GET /auth/founding-status failed: %s", e)
        return {"total_academies": 0, "total_athletes": 0}


@router.post("/register-academy")
@limiter.limit("10/hour")
def register_academy(request: Request, body: AcademyRegisterRequest):
    try:
        existing_email = safe_query(
            lambda sb: sb.table("academies")
            .select("id")
            .eq("email", body.email.strip().lower())
            .execute().data
        )
        if existing_email:
            raise HTTPException(status_code=400, detail="Email already registered. Please sign in.")

        existing_name = safe_query(
            lambda sb: sb.table("academies")
            .select("id")
            .ilike("name", body.name.strip())
            .execute().data
        )
        if existing_name:
            raise HTTPException(status_code=400, detail="Academy name already taken.")

        slug = body.name.lower().strip().replace(" ", "-")
        trial_ends_at = (datetime.now(timezone.utc) + timedelta(days=14)).isoformat()

        pw_hash = bcrypt.hashpw(body.password.encode(), bcrypt.gensalt()).decode()

        academy_type = body.academy_type if body.academy_type in ('sport', 'gym') else 'sport'

        result = safe_query(
            lambda sb: sb.table("academies").insert({
                "name":          body.name.strip(),
                "email":         body.email.strip().lower(),
                "slug":          slug,
                "password":      pw_hash,
                "plan":          "free",
                "trial_ends_at": trial_ends_at,
                "academy_type":  academy_type,
            }).execute().data
        )

        return {
            "message":       "Academy created",
            "academy_id":    result[0]["id"],
            "academy_name":  result[0]["name"],
            "plan":          "free",
            "trial_ends_at": trial_ends_at,
            "academy_type":  result[0].get("academy_type", "sport"),
            "session_time":  None,
            "coach_name":    "",
            # Shown once, on the device that has just set the academy up.
            "first_coach_password": FIRST_COACH_PASSWORD,
            "pass":          passes.for_academy(result[0]),
        }
    except HTTPException:
        raise
    except Exception as e:
        log.error("POST /auth/register-academy failed: %s", e)
        raise HTTPException(status_code=500, detail="Registration failed. Please try again.")


def _is_academy_password(academy: dict, password: str) -> bool:
    stored = academy["password"]
    # support both bcrypt hashes and legacy plaintext passwords
    try:
        return bcrypt.checkpw(password.encode(), stored.encode())
    except Exception:
        return bool(stored) and stored == password


@router.post("/academy-login")
@limiter.limit("10/minute")
def academy_login(request: Request, body: AcademyLoginRequest):
    try:
        result = safe_query(
            lambda sb: sb.table("academies")
            .select("*")
            .eq("email", body.email.strip().lower())
            .execute().data
        )

        if not result:
            result = safe_query(
                lambda sb: sb.table("academies")
                .select("*")
                .ilike("name", body.email.strip())
                .execute().data
            )

        if not result:
            raise HTTPException(status_code=401, detail="Account not found. Please register first.")

        academy = result[0]

        if not _is_academy_password(academy, body.password):
            raise HTTPException(status_code=401, detail="Incorrect password.")

        return {
            "academy_id":    academy["id"],
            "academy_name":  academy["name"],
            "plan":          academy["plan"],
            "trial_ends_at": academy.get("trial_ends_at"),
            "academy_type":  academy.get("academy_type", "sport"),
            "session_time":  academy.get("session_time"),
            # What the coach is called, for the app to greet them by. Blank
            # until they fill it in; the app falls back to "coach".
            "coach_name":    academy.get("coach_name") or "",
            "pass":          passes.for_academy(academy),
        }
    except HTTPException:
        raise
    except Exception as e:
        log.error("POST /auth/academy-login failed: %s", e)
        raise HTTPException(status_code=500, detail="Login failed. Please try again.")


class AcademyProfileRequest(BaseModel):
    academy_id: str
    coach_name: str


@router.post("/academy-profile")
@limiter.limit("20/minute")
def update_academy_profile(request: Request, body: AcademyProfileRequest):
    """Set what the coach is called.

    Separate from the login payload on purpose: it is the only field here
    that a coach can change about themselves, and it carries no credential.
    """
    name = body.coach_name.strip()[:60]
    try:
        safe_query(
            lambda sb: sb.table("academies")
            .update({"coach_name": name})
            .eq("id", body.academy_id)
            .execute()
        )
        return {"coach_name": name}
    except Exception as e:
        log.error("POST /auth/academy-profile failed: %s", e)
        raise HTTPException(status_code=500, detail="Could not save that.")


# What a coach types until the academy chooses its own password, and what a
# coach of one sport does, such as skatingcoach123.
FIRST_COACH_PASSWORD = "admin123"
_FIRST_SPORT_PASSWORD = re.compile(r"([a-z]+)coach123")
HEAD = "head"


def _sport_key(sport) -> str:
    return re.sub(r"[^a-z]", "", str(sport or "").lower())


def _is_first_password(typed: str) -> bool:
    plain = re.sub(r"\s", "", typed.lower())
    return plain == FIRST_COACH_PASSWORD or bool(_FIRST_SPORT_PASSWORD.fullmatch(plain))


def _coach_for(academy: dict, typed: str) -> Optional[tuple]:
    """Which coach a password belongs to, as (key, still the first password), or None.

    Once the head coach has chosen a password, the ready-made ones for each
    sport stop working too. Otherwise anybody could still walk in with those.
    """
    own = academy.get("coach_passwords") or {}
    typed = typed.strip()
    if not typed:
        return None
    for key, hashed in own.items():
        if password_ok(typed, hashed):
            return key, False
    if own.get(HEAD):
        return None
    plain = re.sub(r"\s", "", typed.lower())
    if plain == FIRST_COACH_PASSWORD:
        return HEAD, True
    sport = _FIRST_SPORT_PASSWORD.fullmatch(plain)
    if sport and sport[1] not in own:
        return sport[1], True
    return None


def _academy_by_id(academy_id: str) -> dict:
    found = safe_query(lambda sb: sb.table("academies").select("*").eq("id", academy_id).execute().data)
    if not found:
        raise HTTPException(status_code=404, detail="Academy not found.")
    return found[0]


def _sports_of(academy_id: str) -> list:
    rows = safe_query(
        lambda sb: sb.table("athletes").select("sport").eq("academy_id", academy_id).eq("is_deleted", False).execute().data
    ) or []
    return sorted({(r.get("sport") or "").strip() for r in rows} - {""})


class CoachLoginRequest(BaseModel):
    academy_id: str
    password: str


@router.post("/coach-login")
@limiter.limit("10/minute")
def coach_login(request: Request, body: CoachLoginRequest):
    """Checks a coach's password, and says which sport they look after. Blank means all of them."""
    try:
        academy = _academy_by_id(body.academy_id)
        who = _coach_for(academy, body.password)
        if not who:
            raise HTTPException(status_code=401, detail="That password isn't right.")
        key, first = who
        sport = ""
        if key != HEAD:
            # In the academy's own spelling, which is what its athletes are listed under.
            sport = next((s for s in _sports_of(body.academy_id) if _sport_key(s) == key), key.capitalize())
        return {"coach_sport": sport, "first_password": first, "pass": passes.for_coach(academy, key, sport)}
    except HTTPException:
        raise
    except Exception as e:
        log.error("POST /auth/coach-login failed: %s", e)
        raise HTTPException(status_code=500, detail="Login failed. Please try again.")


class CoachPasswordRequest(BaseModel):
    academy_id: str
    current_password: str
    new_password: str
    # Whose password this is: blank for the head coach, or a sport.
    coach_sport: str = ""


@router.post("/coach-password")
@limiter.limit("10/minute")
def change_coach_password(request: Request, body: CoachPasswordRequest):
    """A coach chooses a new password, having typed the one they use now.

    The head coach can also set one for a coach of a single sport, by typing
    their own. The academy's password opens nothing here: every athlete has it.
    """
    try:
        academy = _academy_by_id(body.academy_id)
        target = _sport_key(body.coach_sport) or HEAD
        who = _coach_for(academy, body.current_password)
        if not who or who[0] not in (target, HEAD):
            raise HTTPException(status_code=403, detail="Your current password isn't right.")
        new = body.new_password.strip()
        if _is_first_password(new):
            raise HTTPException(status_code=422, detail="Choose one that isn't a first password.")
        if _is_academy_password(academy, new):
            raise HTTPException(status_code=422, detail="Your athletes know the academy's password. Choose a different one.")
        taken = _coach_for(academy, new)
        if taken:
            raise HTTPException(status_code=422, detail="Choose a password you aren't using already." if taken[0] == target
                                else "Another coach here uses that one. Choose a different password.")
        own = {**(academy.get("coach_passwords") or {}), target: hash_password(new)}
        try:
            saved = safe_query(
                lambda sb: sb.table("academies").update({"coach_passwords": own}).eq("id", body.academy_id).execute().data
            )
        except Exception as e:
            if any(code in str(e) for code in ("PGRST204", "42703")):
                raise HTTPException(status_code=503, detail="Changing the coach password isn't switched on yet.") from e
            raise
        if not saved:
            raise RuntimeError("no row was updated")
        passes.forget(body.academy_id)
        # Every other device is signed out. This one goes on with a new pass.
        mine = {"pass": passes.for_coach({**academy, "coach_passwords": own}, target, me(request).sport)} if target == who[0] else {}
        return {"status": "changed", **mine}
    except HTTPException:
        raise
    except ProfileError as e:
        raise HTTPException(status_code=422, detail=str(e))
    except Exception as e:
        log.error("POST /auth/coach-password failed: %s", e)
        raise HTTPException(status_code=500, detail="Could not change the password. Try again.")


class AthleteLoginRequest(BaseModel):
    password: str
    # Either identifies the academy: the id once the academy has signed in,
    # or the name when the athlete is starting from scratch.
    academy_id: Optional[str] = None
    academy_name: Optional[str] = None
    # Needed by athletes who chose their own password.
    athlete_name: Optional[str] = None


def _is_password(athlete: dict, password: str) -> bool:
    """Whether this is the athlete's password: their own, or the default until they set one."""
    hashed = athlete.get("password_hash")
    if hashed:
        return password_ok(password, hashed)
    return _athlete_password(athlete["name"]) == password.strip().lower()


def _match_athlete(athletes: list, password: str, name: Optional[str]) -> Optional[dict]:
    """Whoever this password belongs to.

    An athlete who made their own profile is found by name and has their own
    password. Everybody else still has the default one, which names them by
    itself, so a misspelt name does not keep them out.
    """
    supplied = password.strip()
    if name and name.strip():
        named = [a for a in athletes if same_name(a["name"], name)]
        for a in named:
            if _is_password(a, supplied):
                return a
        if named:
            return None
    return next(
        (
            a for a in athletes
            if not a.get("password_hash") and _athlete_password(a["name"]) == supplied.lower()
        ),
        None,
    )


def hash_password_text(password: str) -> str:
    """Hashes a password as it is. The default ones can be shorter than a new one may be."""
    return bcrypt.hashpw(password.encode(), bcrypt.gensalt()).decode()


def _athlete_password(name: str) -> str:
    """The default athlete password: first name + surname initial + 123.

    Mirrors getAthletePassword in the web client. Both sides are temporary and
    go away when athletes get real credentials; keep them in step until then.
    """
    parts = name.strip().split()
    first = parts[0].lower() if parts else ""
    initial = parts[1][0].lower() if len(parts) > 1 and parts[1] else ""
    return f"{first}{initial}123"


@router.post("/athlete-login")
@limiter.limit("10/minute")
def athlete_login(request: Request, body: AthleteLoginRequest):
    """Resolve an academy, and the athlete a password belongs to.

    The web client does this by downloading the whole squad and matching in the
    browser. Doing it here means the roster never leaves the server.
    """
    try:
        if body.academy_id:
            academies = safe_query(
                lambda sb: sb.table("academies")
                .select("id, name, academy_type")
                .eq("id", body.academy_id)
                .execute().data
            )
        elif body.academy_name:
            academies = safe_query(
                lambda sb: sb.table("academies")
                .select("id, name, academy_type")
                .ilike("name", body.academy_name.strip())
                .execute().data
            )
        else:
            raise HTTPException(status_code=400,
                                detail="academy_id or academy_name is required")
        if not academies:
            raise HTTPException(status_code=404, detail="Academy not found. Check the spelling with your coach.")

        academy = academies[0]
        athletes = safe_query(
            lambda sb: sb.table("athletes")
            .select("*")
            .eq("academy_id", academy["id"])
            .eq("is_deleted", False)
            .execute().data
        ) or []

        matched = _match_athlete(athletes, body.password, body.athlete_name)
        if not matched:
            raise HTTPException(status_code=401, detail="Incorrect name or password.")

        return {
            "academy_id":   academy["id"],
            "academy_name": academy["name"],
            "academy_type": academy.get("academy_type", "sport"),
            "athlete_name": matched["name"],
            "sport":        matched.get("sport") or "",
            "pass":         passes.for_athlete(academy["id"], matched),
        }
    except HTTPException:
        raise
    except Exception as e:
        log.error("POST /auth/athlete-login failed: %s", e)
        raise HTTPException(status_code=500, detail="Login failed. Please try again.")


class ParentLoginRequest(BaseModel):
    academy_id: str
    athlete_name: str
    code: str


@router.post("/parent-login")
@limiter.limit("10/minute")
def parent_login(request: Request, body: ParentLoginRequest):
    """A parent opens one child's page with the code the coach gave them."""
    try:
        academies = safe_query(
            lambda sb: sb.table("academies").select("id, name, academy_type, plan").eq("id", body.academy_id).execute().data
        )
        athletes = safe_query(
            lambda sb: sb.table("athletes").select("*").eq("academy_id", body.academy_id).eq("is_deleted", False).execute().data
        ) or []
    except Exception as e:
        log.error("POST /auth/parent-login failed: %s", e)
        raise HTTPException(status_code=500, detail="Login failed. Please try again.")
    child = next((a for a in athletes if same_name(a["name"], body.athlete_name)
                  and passes.same_code(body.code, body.academy_id, a["id"])), None)
    if not child or not academies:
        # The same words whether the name or the code is wrong.
        raise HTTPException(status_code=401, detail="That name and code don't match. The coach can give you the code.")
    home = academies[0]
    return {
        "athlete_name": child["name"], "sport": child.get("sport") or "",
        "academy_id": home["id"], "academy_name": home["name"], "academy_type": home.get("academy_type") or "sport",
        "pass": passes.for_parent(body.academy_id, child),
    }


@router.get("/parent-code/{athlete_id}")
def parent_code(request: Request, athlete_id: str):
    """The code a coach gives to one athlete's parents."""
    academy_id = me(request).academy_id
    try:
        found = safe_query(
            lambda sb: sb.table("athletes").select("id").eq("id", athlete_id).eq("academy_id", academy_id).eq("is_deleted", False).execute().data
        )
    except Exception as e:
        log.error("GET /auth/parent-code failed: %s", e)
        raise HTTPException(status_code=500, detail="The code didn't load. Try again.")
    if not found:
        raise HTTPException(status_code=404, detail="Athlete not found.")
    return {"code": passes.parent_code(academy_id, athlete_id)}


class AthletePasswordRequest(BaseModel):
    academy_id: str
    athlete_name: str
    current_password: str
    new_password: str


@router.post("/athlete-password")
@limiter.limit("10/minute")
def change_athlete_password(request: Request, body: AthletePasswordRequest):
    """An athlete sets a new password, having typed the one they have now."""
    try:
        athletes = safe_query(
            lambda sb: sb.table("athletes")
            .select("*")
            .eq("academy_id", body.academy_id)
            .eq("is_deleted", False)
            .execute().data
        ) or []
        athlete = next(
            (
                a for a in athletes
                if same_name(a["name"], body.athlete_name) and _is_password(a, body.current_password)
            ),
            None,
        )
        if not athlete:
            raise HTTPException(status_code=403, detail="Your current password isn't right.")
        if _is_password(athlete, body.new_password):
            raise HTTPException(status_code=422, detail="Choose a password you aren't using already.")
        hashed = hash_password(body.new_password)
        saved = safe_query(
            lambda sb: sb.table("athletes")
            .update({"password_hash": hashed})
            .eq("id", athlete["id"])
            .eq("academy_id", body.academy_id)
            .execute().data
        )
        if not saved:
            raise RuntimeError("no row was updated")
        passes.forget(body.academy_id)
        return {"status": "changed", "pass": passes.for_athlete(body.academy_id, {**athlete, "password_hash": hashed})}
    except HTTPException:
        raise
    except ProfileError as e:
        raise HTTPException(status_code=422, detail=str(e))
    except Exception as e:
        log.error("POST /auth/athlete-password failed: %s", e)
        raise HTTPException(status_code=500, detail="Could not change your password. Try again.")


class AthleteResetRequest(BaseModel):
    academy_id: str
    athlete_id: str
    academy_password: str


# Without the letters and digits people mix up when reading them out.
_READABLE = "abcdefghjkmnpqrstuvwxyz23456789"


def _temporary_password() -> str:
    text = "".join(secrets.choice(_READABLE) for _ in range(8))
    return f"{text[:4]}-{text[4:]}"


@router.post("/athlete-reset")
@limiter.limit("5/minute")
def reset_athlete_password(request: Request, body: AthleteResetRequest):
    """A coach gives an athlete who forgot theirs a temporary password.

    The academy's own password is asked for again: knowing an academy's id
    must not be enough to get into its athletes' accounts.
    """
    try:
        academies = safe_query(
            lambda sb: sb.table("academies").select("*").eq("id", body.academy_id).execute().data
        )
        if not academies or not _is_academy_password(academies[0], body.academy_password):
            raise HTTPException(status_code=403, detail="That isn't the academy's password.")
        password = _temporary_password()
        hashed = hash_password(password)
        saved = safe_query(
            lambda sb: sb.table("athletes")
            .update({"password_hash": hashed})
            .eq("id", body.athlete_id)
            .eq("academy_id", body.academy_id)
            .eq("is_deleted", False)
            .execute().data
        )
        if not saved:
            raise HTTPException(status_code=404, detail="Athlete not found.")
        passes.forget(body.academy_id)
        return {"password": password}
    except HTTPException:
        raise
    except Exception as e:
        log.error("POST /auth/athlete-reset failed: %s", e)
        raise HTTPException(status_code=500, detail="Could not reset the password. Try again.")
