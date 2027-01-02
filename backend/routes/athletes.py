import logging
from datetime import datetime, timezone

from fastapi import APIRouter, Query, HTTPException, Request

import passes
import profiles
from access import me
from routes.ai import invalidate_ai_cache
from db import safe_query
from limiter import limiter
from trial import require_active_trial, enforce_athlete_cap

router = APIRouter()
log = logging.getLogger(__name__)


def require_academy(academy_id: str):
    if not academy_id:
        raise HTTPException(status_code=400, detail="academy_id is required")
    return academy_id


@router.get("")
def get_athletes(request: Request, academy_id: str = Query(...)):
    """The whole squad for a coach, and only themselves for everybody else."""
    require_academy(academy_id)
    who = me(request)
    try:
        response = safe_query(
            lambda sb: sb.table("athletes")
            .select("*")
            .eq("academy_id", academy_id)
            .eq("is_deleted", False)
            .execute()
        )
        rows = response.data or []
        if who.role == passes.ACADEMY:
            # Before anybody has said who they are: enough to count, and no more.
            return [{"name": profiles.nameless(a["name"]), "sport": a.get("sport")} for a in rows]
        if who.role != passes.COACH:
            rows = [a for a in rows if str(a["id"]) == who.athlete_id]
        return [profiles.without_private(a) for a in rows]
    except Exception as e:
        log.error("GET /athletes failed: %s", e)
        return []


@router.post("")
def add_athlete(athlete: dict, academy_id: str = Query(...)):
    require_active_trial(academy_id)
    require_academy(academy_id)
    enforce_athlete_cap(academy_id)
    try:
        athlete = {k: v for k, v in athlete.items() if k not in profiles.PRIVATE}
        athlete["academy_id"] = academy_id
        athlete["is_deleted"] = False
        response = safe_query(lambda sb: sb.table("athletes").insert(athlete).execute())
        return response.data
    except Exception as e:
        log.error("POST /athletes failed: %s", e)
        raise HTTPException(status_code=500, detail="Could not add athlete. Try again.")


@router.post("/join")
@limiter.limit("60/hour")
def join_academy(request: Request, body: dict, academy_id: str = Query(...)):
    """An athlete makes their own profile, with a password of their own."""
    require_academy(academy_id)
    require_active_trial(academy_id)
    try:
        row = profiles.new_profile(body)
        row["password_hash"] = profiles.hash_password(body.get("password"))
    except profiles.ProfileError as e:
        raise HTTPException(status_code=422, detail=str(e))
    enforce_athlete_cap(academy_id)
    try:
        squad = safe_query(
            lambda sb: sb.table("athletes")
            .select("name")
            .eq("academy_id", academy_id)
            .eq("is_deleted", False)
            .execute().data
        ) or []
        # Check-ins are kept by name, so two people cannot share one.
        if any(profiles.same_name(a["name"], row["name"]) for a in squad):
            raise HTTPException(
                status_code=409,
                detail="Somebody with that name is already here. If it's you, sign in, or ask your coach.",
            )
        row.update(academy_id=academy_id, is_deleted=False)
        made = safe_query(lambda sb: sb.table("athletes").insert(row).execute().data)[0]
    except HTTPException:
        raise
    except Exception as e:
        log.error("POST /athletes/join failed: %s", e)
        if _not_migrated(e):
            raise HTTPException(
                status_code=503,
                detail="New profiles aren't switched on yet. Ask your coach to add you.",
            )
        raise HTTPException(status_code=500, detail="Could not create your profile. Try again.")
    passes.forget(academy_id)
    return {"id": made["id"], "name": made["name"], "sport": made.get("sport", ""), "pass": passes.for_athlete(academy_id, made)}


def _not_migrated(e: Exception) -> bool:
    """Whether the database is missing what supabase_profiles_migration.sql adds."""
    return getattr(e, "code", None) in {"PGRST204", "PGRST205", "42703", "42P01"}


def _require_athlete(athlete_id: str, academy_id: str):
    found = safe_query(
        lambda sb: sb.table("athletes")
        .select("id")
        .eq("id", athlete_id)
        .eq("academy_id", academy_id)
        .eq("is_deleted", False)
        .execute().data
    )
    if not found:
        raise HTTPException(status_code=404, detail="Athlete not found.")


@router.get("/{athlete_id}/photo")
def get_photo(athlete_id: str, academy_id: str = Query(...)):
    require_academy(academy_id)
    try:
        rows = safe_query(
            lambda sb: sb.table("athlete_photos")
            .select("image")
            .eq("athlete_id", athlete_id)
            .eq("academy_id", academy_id)
            .execute().data
        )
        return {"image": rows[0]["image"] if rows else None}
    except Exception as e:
        log.error("GET /athletes/%s/photo failed: %s", athlete_id, e)
        return {"image": None}


@router.post("/{athlete_id}/photo")
@limiter.limit("120/hour")
def save_photo(request: Request, athlete_id: str, body: dict, academy_id: str = Query(...)):
    require_academy(academy_id)
    require_active_trial(academy_id)
    try:
        image = profiles.check_photo(body.get("image"))
    except profiles.ProfileError as e:
        raise HTTPException(status_code=422, detail=str(e))
    now = datetime.now(timezone.utc).isoformat()
    try:
        _require_athlete(athlete_id, academy_id)
        safe_query(
            lambda sb: sb.table("athlete_photos")
            .upsert({
                "athlete_id": athlete_id,
                "academy_id": academy_id,
                "image": image,
                "updated_at": now,
            })
            .execute()
        )
        # Tells the app which copy of the photo is the newest.
        safe_query(
            lambda sb: sb.table("athletes")
            .update({"photo_at": now})
            .eq("id", athlete_id)
            .eq("academy_id", academy_id)
            .execute()
        )
        return {"photo_at": now}
    except HTTPException:
        raise
    except Exception as e:
        log.error("POST /athletes/%s/photo failed: %s", athlete_id, e)
        raise HTTPException(status_code=500, detail="Could not save the photo. Try again.")


@router.delete("/{athlete_id}")
def delete_athlete(athlete_id: str, academy_id: str = Query(...)):
    require_academy(academy_id)
    try:
        safe_query(
            lambda sb: sb.table("athletes")
            .update({"is_deleted": True})
            .eq("id", athlete_id)
            .eq("academy_id", academy_id)
            .execute()
        )
        passes.forget(academy_id)
        return {"message": "Athlete deleted"}
    except Exception as e:
        log.error("DELETE /athletes/%s failed: %s", athlete_id, e)
        raise HTTPException(status_code=500, detail="Could not delete athlete. Try again.")


def _rename(athlete_id: str, academy_id: str, name: str):
    """Gives an athlete a new name, and takes everything filed under the old one along."""
    try:
        people = safe_query(
            lambda sb: sb.table("athletes")
            .select("id, name, is_deleted, password_hash")
            .eq("academy_id", academy_id)
            .execute().data
        ) or []
        person = next((a for a in people if str(a["id"]) == str(athlete_id) and not a.get("is_deleted")), None)
        if not person:
            raise HTTPException(status_code=404, detail="Athlete not found.")
        if person["name"] == name:
            return
        # Somebody who has left still has check-ins under their name, so
        # taking it over would mix two people's records.
        if any(a is not person and profiles.same_name(a["name"], name) for a in people):
            raise HTTPException(
                status_code=409,
                detail="That name is already used at this academy. Add a middle name or an initial.",
            )
        if not person.get("password_hash"):
            # The first password is made from the name. Keep the one they know.
            from routes.auth import _athlete_password, hash_password_text
            kept = hash_password_text(_athlete_password(person["name"]))
            safe_query(
                lambda sb: sb.table("athletes").update({"password_hash": kept})
                .eq("id", athlete_id).eq("academy_id", academy_id).execute()
            )
        safe_query(
            lambda sb: sb.rpc("rename_athlete", {
                "p_athlete": str(athlete_id), "p_academy": academy_id, "p_name": name,
            }).execute()
        )
        invalidate_ai_cache(person["name"], academy_id)
        invalidate_ai_cache(name, academy_id)
        passes.forget(academy_id)
    except HTTPException:
        raise
    except Exception as e:
        log.error("renaming athlete %s failed: %s", athlete_id, e)
        raise HTTPException(status_code=500, detail="Your name didn't change. Try again.")


@router.patch("/{athlete_id}")
def update_athlete(request: Request, athlete_id: str, updates: dict, academy_id: str = Query(...)):
    require_academy(academy_id)
    try:
        allowed = profiles.changes(updates)
        name = profiles.clean_name(allowed.pop("name")) if "name" in allowed else None
    except profiles.ProfileError as e:
        raise HTTPException(status_code=422, detail=str(e))
    if name:
        _rename(athlete_id, academy_id, name)
    done = {"status": "updated"}
    if name and me(request).role == passes.ATHLETE:
        # A new name can settle their first password, which their pass hangs on.
        row = safe_query(lambda sb: sb.table("athletes").select("*").eq("id", athlete_id).eq("academy_id", academy_id).execute().data)
        done["pass"] = passes.for_athlete(academy_id, row[0])
    if not allowed:
        return done
    try:
        safe_query(
            lambda sb: sb.table("athletes")
            .update(allowed)
            .eq("id", athlete_id)
            .eq("academy_id", academy_id)
            .execute()
        )
        return done
    except Exception as e:
        log.error("PATCH /athletes/%s failed: %s", athlete_id, e)
        raise HTTPException(status_code=500, detail="Could not update athlete. Try again.")
