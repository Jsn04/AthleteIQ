import logging

from fastapi import APIRouter, HTTPException, Query, Request
from pydantic import BaseModel

from db import safe_query
from limiter import limiter

router = APIRouter()
log = logging.getLogger(__name__)


class DeviceRegisterRequest(BaseModel):
    token: str
    athlete_name: str
    platform: str = "mobile"
    role: str = "athlete"
    coachSport: str = ""


class DeviceRemoveRequest(BaseModel):
    token: str


@router.post("")
@limiter.limit("30/hour")
def register_device(request: Request, body: DeviceRegisterRequest,
                    academy_id: str = Query(...)):
    """Record where to send this athlete's reminder.

    FCM reissues tokens on its own schedule and the same phone can be handed
    to a different athlete, so the token is the key: re-registering simply
    moves it to whoever is signed in now.
    """
    if not academy_id:
        raise HTTPException(status_code=400, detail="academy_id is required")
    if body.role not in ("athlete", "coach"):
        raise HTTPException(status_code=400, detail="Invalid role")
    try:
        row = {
            "token":        body.token,
            "academy_id":   academy_id,
            "athlete_name": body.athlete_name.strip(),
            "platform":     body.platform,
        }
        try:
            safe_query(lambda sb: sb.table("device_tokens")
                       .upsert({**row, "role": body.role, "coach_sport": body.coachSport.strip()},
                               on_conflict="token").execute())
        except Exception as exc:
            # Older installations can still register athletes before the migration.
            if body.role != "athlete" or not any(code in str(exc) for code in ("PGRST204", "42703")):
                raise
            safe_query(lambda sb: sb.table("device_tokens")
                       .upsert(row, on_conflict="token").execute())
        return {"ok": True}
    except Exception as e:
        log.error("POST /devices failed: %s", e)
        raise HTTPException(status_code=500, detail="Could not register device.")


@router.post("/remove")
@limiter.limit("30/hour")
def remove_device(request: Request, body: DeviceRemoveRequest):
    """Drop a token at sign-out so reminders stop reaching that phone."""
    try:
        safe_query(
            lambda sb: sb.table("device_tokens")
            .delete()
            .eq("token", body.token)
            .execute()
        )
        return {"ok": True}
    except Exception as e:
        log.error("POST /devices/remove failed: %s", e)
        raise HTTPException(status_code=500, detail="Could not remove device.")
