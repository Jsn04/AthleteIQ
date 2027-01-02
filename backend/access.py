"""Who may ask for what. Every address the server answers is listed here.

An address without a rule is refused, so a new one stays closed until
somebody has decided who it is for.
"""
import asyncio
import logging
import re

from fastapi import HTTPException, Request

import passes
from passes import ACADEMY, ATHLETE, COACH, PARENT, Who
from profiles import same_name

log = logging.getLogger(__name__)

SIGN_IN = "Please sign in again."
NOT_YOURS = "You can't open this."

PUBLIC = "public"
STAFF = {"who": {COACH}}
OWN = {"who": {COACH, ATHLETE, PARENT}, "own": "athlete_name"}          # anybody's for a coach, else their own
MINE = {"who": {COACH, ATHLETE}, "own": "athlete_name"}                 # the same, but parents only look
OWN_ID = {"who": {COACH, ATHLETE, PARENT}, "own": "athlete_id"}
MINE_ID = {"who": {COACH, ATHLETE}, "own": "athlete_id"}
LISTED = {"who": {COACH, ATHLETE, PARENT, ACADEMY}}                     # the route gives each what is theirs
DOOR = {"who": {ACADEMY}}
BILLING = {"who": {ACADEMY, COACH}}
ANY = {"who": {COACH, ATHLETE, PARENT, ACADEMY}}

RULES = {
    "GET /": PUBLIC,
    "GET /health": PUBLIC,
    "GET /auth/founding-status": PUBLIC,
    "POST /auth/register-academy": PUBLIC,
    "POST /auth/academy-login": PUBLIC,
    # A parent has a code for one child, so the academy's password is not theirs to know.
    "POST /auth/parent-login": PUBLIC,
    "POST /payments/webhook": PUBLIC,      # signed by the payment provider
    "POST /devices/remove": PUBLIC,        # only the phone itself knows its token

    # The academy is signed in; these find out who is holding the device.
    "POST /auth/coach-login": DOOR,
    "POST /auth/athlete-login": DOOR,
    "POST /athletes/join": DOOR,

    "POST /auth/academy-profile": STAFF,
    "POST /auth/coach-password": STAFF,
    "POST /auth/athlete-password": {"who": {ATHLETE}, "own": "athlete_name"},
    "POST /auth/athlete-reset": STAFF,
    "GET /auth/parent-code/{athlete_id}": STAFF,

    "GET /athletes": LISTED,
    "POST /athletes": STAFF,
    "GET /athletes/{athlete_id}/photo": OWN_ID,
    "POST /athletes/{athlete_id}/photo": MINE_ID,
    "PATCH /athletes/{athlete_id}": MINE_ID,
    "DELETE /athletes/{athlete_id}": STAFF,

    "GET /wellness": LISTED,
    "POST /wellness": MINE,
    "POST /wellness/training-log": STAFF,
    "POST /wellness/bulk-training-log": STAFF,
    "GET /wellness/training-log/{athlete_name}": OWN,
    "GET /wellness/all": STAFF,
    "GET /wellness/history/{athlete_name}": OWN,
    "POST /wellness/session-time": STAFF,
    "GET /wellness/session-time": ANY,
    "GET /wellness/session-status": STAFF,

    "POST /ai/analyze-checkins": STAFF,
    "GET /ai/insights/{athlete_name}": OWN,
    "GET /ai/squad-scores": STAFF,
    "GET /ai/squad-insights": STAFF,
    "GET /ai/weekly-summary/{athlete_name}": OWN,
    "DELETE /ai/cache/{athlete_name}": STAFF,
    "GET /ai/injury-risk/{athlete_name}": OWN,
    "GET /ai/drills/{athlete_name}": OWN,
    "GET /ai/parent-recovery/{athlete_name}": OWN,
    "POST /assistant/ask": {**OWN, "says": "role"},

    "GET /performance": STAFF,
    "GET /performance/{athlete_name}": OWN,
    "POST /performance": STAFF,
    "POST /performance/squad": STAFF,
    "DELETE /performance/{result_id}": STAFF,

    "POST /attendance": STAFF,
    "GET /attendance/today": STAFF,
    "GET /attendance/{athlete_name}": OWN,

    "POST /injuries": STAFF,
    "GET /injuries/{athlete_name}": OWN,
    "PATCH /injuries/{injury_id}": STAFF,

    "POST /messages": {**MINE, "says": "sender"},
    "GET /messages/threads": STAFF,
    "GET /messages/{athlete_name}": MINE,
    "POST /messages/read": {**MINE, "says": "reader"},

    "POST /reports/weekly/{report_id}/pdf": {"who": {COACH, ATHLETE, PARENT}},
    "GET /reports/weekly/{athlete_name}": OWN,
    "PATCH /reports/weekly/{report_id}/note": STAFF,

    "POST /session-planner/generate": STAFF,
    "POST /session-planner/week": STAFF,
    "POST /session-planner/swap": STAFF,

    "POST /vitals": MINE,
    "GET /vitals/{athlete_name}": OWN,
    "GET /vitals/today/{athlete_name}": OWN,

    "POST /devices": {**MINE, "says": "role"},
    "POST /payments/create-order": BILLING,
    "POST /payments/verify": BILLING,
}


# Worked out from the address itself and not from what the framework calls it,
# which has changed between its versions. Plain addresses go before ones with a
# name in them: /messages/threads is not a thread with somebody called "threads".
_SHAPES = [
    (rule.split(" ")[0], re.compile(re.sub(r"\\\{\w+\\\}", "[^/]+", re.escape(rule.split(" ")[1]))), rule)
    for rule in sorted(RULES, key=lambda r: r.count("{"))
]


def rule_for(method: str, path: str):
    """The name of the rule an address falls under, or None."""
    method = "GET" if method == "HEAD" else method
    return next((name for m, shape, name in _SHAPES if m == method and shape.fullmatch(path)), None)


def me(request: Request) -> Who:
    """Whoever is asking. Set by `guard` before any route runs."""
    return request.state.who


async def _sent(request: Request) -> dict:
    """What came with the request, when it is a form and not a file."""
    if request.method not in ("POST", "PUT", "PATCH") or "json" not in request.headers.get("content-type", "json"):
        return {}
    try:
        body = await request.json()
    except ValueError:
        return {}
    return body if isinstance(body, dict) else {}


async def guard(request: Request):
    """Runs before every route."""
    address = rule_for(request.method, request.scope["path"])
    rule = RULES.get(address)
    # The route about to run must be the one the rule was written for.
    if address and set(re.findall(r"{(\w+)}", address)) != set(request.path_params):
        rule = None
    if rule is PUBLIC:
        return
    if rule is None:
        log.error("no access rule for %s %s", request.method, request.scope["path"])
        raise HTTPException(status_code=403, detail=NOT_YOURS)

    kind, _, token = request.headers.get("authorization", "").partition(" ")
    who = None
    if kind.lower() == "bearer" and token:
        try:
            who = await asyncio.to_thread(passes.holder, token.strip())
        except Exception as e:
            log.error("could not check a pass: %s", e)
            raise HTTPException(status_code=503, detail="The server is busy. Try again in a moment.")
    if not who:
        raise HTTPException(status_code=401, detail=SIGN_IN)
    if who.role not in rule["who"]:
        raise HTTPException(status_code=403, detail=NOT_YOURS)

    body = await _sent(request)
    # Whatever academy is named must be their own.
    named = [v for v in (*request.query_params.getlist("academy_id"), body.get("academy_id")) if v not in (None, "")]
    if any(str(v) != who.academy_id for v in named):
        raise HTTPException(status_code=403, detail=NOT_YOURS)
    if "says" in rule and body.get(rule["says"]) != who.role:
        raise HTTPException(status_code=403, detail=NOT_YOURS)

    if who.role in (ATHLETE, PARENT) and "own" in rule:
        field = rule["own"]
        wanted = request.path_params.get(field) or body.get(field)
        mine = str(wanted) == who.athlete_id if field == "athlete_id" else same_name(wanted, who.name)
        if not wanted or not mine:
            raise HTTPException(status_code=403, detail=NOT_YOURS)
    request.state.who = who
