"""The pass a person gets when they sign in, and who it says they are.

A pass is a short signed text. The server keeps nothing: it checks its own
signature, then looks at whether the password it was given for is still the
one in use, so changing a password signs every other device out.
"""
import base64
import hashlib
import hmac
import json
import os
import time
from dataclasses import dataclass
from threading import Lock
from typing import Optional

from db import safe_query

ACADEMY, COACH, ATHLETE, PARENT = "academy", "coach", "athlete", "parent"
HEAD = "head"
DAY = 86400
LASTS = {ACADEMY: 180 * DAY, COACH: 60 * DAY, ATHLETE: 90 * DAY, PARENT: 90 * DAY}
# Without the letters and digits people mix up when reading them out.
READABLE = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
CODE_LENGTH = 6


@dataclass(frozen=True)
class Who:
    role: str
    academy_id: str
    sport: str = ""
    athlete_id: str = ""
    name: str = ""


def _secret() -> bytes:
    own = os.getenv("SESSION_SECRET")
    if own:
        return own.encode()
    # Nothing to set up: made from a secret only the server has. Changing that
    # key signs everybody out and changes the parents' codes.
    base = os.getenv("SUPABASE_KEY")
    if not base:
        raise RuntimeError("SESSION_SECRET or SUPABASE_KEY must be set")
    return hashlib.sha256(b"athleteiq sign-in v1|" + base.encode()).digest()


def _mac(purpose: str, text: str) -> bytes:
    return hmac.new(_secret(), f"{purpose}|{text}".encode(), hashlib.sha256).digest()


def _b64(raw: bytes) -> str:
    return base64.urlsafe_b64encode(raw).decode().rstrip("=")


def _stamp(kept: str) -> str:
    """A mark for the password in use, which gives nothing away about it."""
    return _b64(_mac("stamp", kept or ""))[:12]


def _write(role: str, academy_id, stamp: str, **more) -> str:
    body = {"r": role, "a": str(academy_id), "v": stamp, "x": int(time.time()) + LASTS[role], **more}
    text = _b64(json.dumps(body, separators=(",", ":")).encode())
    return f"{text}.{_b64(_mac('pass', text))}"


def _read(token: str) -> Optional[dict]:
    text, _, sign = (token or "").partition(".")
    try:
        if not sign or not hmac.compare_digest(sign, _b64(_mac("pass", text))):
            return None
        body = json.loads(base64.urlsafe_b64decode(text + "=" * (-len(text) % 4)))
    except (ValueError, TypeError):
        return None
    return body if body.get("r") in LASTS and body.get("x", 0) > time.time() else None


# ── what each kind of pass hangs on ─────────────────────────────────────────

def _coach_stamp(academy: dict, key: str) -> str:
    own = academy.get("coach_passwords") or {}
    # The ready-made passwords stop working once the head coach has their own.
    return _stamp(own.get(key) or ("none" if own.get(HEAD) else "first"))


def for_academy(academy: dict) -> str:
    return _write(ACADEMY, academy["id"], _stamp(academy.get("password")))


def for_coach(academy: dict, key: str, sport: str = "") -> str:
    return _write(COACH, academy["id"], _coach_stamp(academy, key), k=key, s=sport)


def for_athlete(academy_id, athlete: dict) -> str:
    return _write(ATHLETE, academy_id, _stamp(athlete.get("password_hash") or "first"), i=str(athlete["id"]))


def for_parent(academy_id, athlete: dict) -> str:
    return _write(PARENT, academy_id, _stamp("parent"), i=str(athlete["id"]))


def parent_code(academy_id, athlete_id) -> str:
    """The code that lets a parent see this one child. Always the same for a child, and never stored."""
    raw = int.from_bytes(_mac("parent", f"{academy_id}|{athlete_id}"), "big")
    out = ""
    for _ in range(CODE_LENGTH):
        raw, at = divmod(raw, len(READABLE))
        out += READABLE[at]
    return out


def same_code(typed: str, academy_id, athlete_id) -> bool:
    plain = "".join(c for c in str(typed or "").upper() if c.isalnum())
    return hmac.compare_digest(plain.encode(), parent_code(academy_id, athlete_id).encode())


# ── who is asking ───────────────────────────────────────────────────────────

_KEEP = 20  # seconds
_known: dict = {}
_lock = Lock()


def forget(academy_id=None):
    """Something about who can sign in has just changed."""
    with _lock:
        _known.clear() if academy_id is None else _known.pop(str(academy_id), None)


def _academy(academy_id: str, fresh: bool = False) -> Optional[dict]:
    """The academy's row and its athletes by id, kept for a few seconds."""
    with _lock:
        had = _known.get(academy_id)
    if had and not fresh and time.monotonic() - had[0] < _KEEP:
        return had[1]
    rows = safe_query(lambda sb: sb.table("academies").select("*").eq("id", academy_id).execute().data)
    if not rows:
        return None
    people = safe_query(
        lambda sb: sb.table("athletes").select("*").eq("academy_id", academy_id).eq("is_deleted", False).execute().data
    ) or []
    found = {"row": rows[0], "people": {str(a["id"]): a for a in people}}
    with _lock:
        _known[academy_id] = (time.monotonic(), found)
    return found


def _match(body: dict, academy: dict) -> Optional[Who]:
    role, aid = body["r"], body["a"]
    if role == ACADEMY:
        ok, who = body["v"] == _stamp(academy["row"].get("password")), Who(role, aid)
    elif role == COACH:
        ok, who = body["v"] == _coach_stamp(academy["row"], body.get("k", HEAD)), Who(role, aid, sport=body.get("s", ""))
    else:
        one = academy["people"].get(body.get("i", ""))
        if not one:
            return None
        ok = body["v"] == _stamp("parent" if role == PARENT else one.get("password_hash") or "first")
        who = Who(role, aid, athlete_id=str(one["id"]), name=one["name"])
    return who if ok else None


def holder(token: str) -> Optional[Who]:
    """Whoever this pass was given to, or None when it is no longer good."""
    body = _read(token)
    if not body:
        return None
    academy = _academy(body["a"])
    who = _match(body, academy) if academy else None
    if not who:
        # It may be newer than what is kept here.
        academy = _academy(body["a"], fresh=True)
        who = _match(body, academy) if academy else None
    return who
