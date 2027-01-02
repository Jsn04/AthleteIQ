"""What an athlete may say about themselves, and how it is checked.

Used by the self-made profiles in routes/athletes.py and by athlete-login in
routes/auth.py.
"""
import base64
import binascii
import hashlib
import os
import re
from datetime import date

import bcrypt

# Never sent to a client, and never written by a plain PATCH.
PRIVATE = {"password_hash"}
PROTECTED = PRIVATE | {"id", "academy_id", "is_deleted", "created_at", "photo_at"}

_TEXT = {
    "gender": 30,
    "position": 60,
    "level": 30,
    "goal": 200,
    "phone": 20,
    "parent_name": 80,
    "parent_phone": 20,
    "parent_email": 120,
    "emergency_name": 80,
    "emergency_phone": 20,
    "medical_notes": 500,
}
_RANGES = {"height_cm": (80, 250), "weight_kg": (15, 250)}
_PHONES = ("phone", "parent_phone", "emergency_phone")
_PHONE = re.compile(r"\d{10,13}")
_EMAIL = re.compile(r"[^@\s]+@[^@\s]+\.[^@\s]+")

MIN_PASSWORD = 8
MAX_PHOTO_BYTES = 400_000


class ProfileError(ValueError):
    """Something to correct, worded for the person filling in the form."""


def same_name(a, b) -> bool:
    """Whether two names are the same apart from capitals and spacing."""
    return " ".join(str(a or "").split()).casefold() == " ".join(str(b or "").split()).casefold()


def age_on(born: date, today: date | None = None) -> int:
    today = today or date.today()
    return today.year - born.year - ((today.month, today.day) < (born.month, born.day))


def clean_name(raw) -> str:
    """A changed name. Some squads go by first names, so one word is enough."""
    name = " ".join(str(raw or "").split())
    if not 2 <= len(name) <= 80:
        raise ProfileError("Enter your full name.")
    return name


def _birth(raw) -> date:
    try:
        born = date.fromisoformat(str(raw or "")[:10])
    except ValueError:
        raise ProfileError("Choose your date of birth.") from None
    if not 4 <= age_on(born) <= 100:
        raise ProfileError("That date of birth doesn't look right.")
    return born


def new_profile(body: dict) -> dict:
    """The row for a new athlete, without its password. Raises ProfileError."""
    name = " ".join(str(body.get("name") or "").split())
    if len(name.split(" ")) < 2 or len(name) > 80:
        raise ProfileError("Enter your first and last name.")
    sport = str(body.get("sport") or "").strip()
    if not sport or len(sport) > 120:
        raise ProfileError("Pick your sport.")
    born = _birth(body.get("date_of_birth"))
    row = {
        "name": name,
        "sport": sport,
        "date_of_birth": born.isoformat(),
        "age": age_on(born),
    }

    for key, limit in _TEXT.items():
        text = str(body.get(key) or "").strip()
        if len(text) > limit:
            raise ProfileError(f"{key.replace('_', ' ').capitalize()} is too long.")
        row[key] = text or None

    for key in _PHONES:
        if row[key] and not _PHONE.fullmatch(re.sub(r"[\s()+-]", "", row[key])):
            raise ProfileError("Phone numbers need 10 digits.")
    if row["parent_email"] and not _EMAIL.fullmatch(row["parent_email"]):
        raise ProfileError("That parent email looks unfinished.")
    if row["age"] < 18 and not (row["parent_name"] and row["parent_phone"]):
        raise ProfileError("Under 18, we need a parent's name and phone number.")

    for key, (low, high) in _RANGES.items():
        raw = body.get(key)
        if raw in (None, ""):
            row[key] = None
            continue
        try:
            value = float(raw)
        except (TypeError, ValueError):
            value = -1
        # Written this way round so that nan is turned down too.
        if not low <= value <= high:
            raise ProfileError(f"{key.split('_')[0].capitalize()} should be between {low} and {high}.")
        row[key] = value
    return row


def hash_password(raw) -> str:
    password = str(raw or "").strip()
    if len(password) < MIN_PASSWORD:
        raise ProfileError(f"The password needs at least {MIN_PASSWORD} characters.")
    # bcrypt reads no further than this.
    if len(password.encode()) > 72:
        raise ProfileError("That password is too long.")
    return bcrypt.hashpw(password.encode(), bcrypt.gensalt()).decode()


def password_ok(raw: str, hashed: str) -> bool:
    try:
        return bcrypt.checkpw(raw.strip().encode()[:72], hashed.encode())
    except ValueError:
        return False


def without_private(row: dict) -> dict:
    return {k: v for k, v in row.items() if k not in PRIVATE}


def changes(updates: dict) -> dict:
    """A PATCH body with the protected columns taken out."""
    allowed = {k: v for k, v in updates.items() if k not in PROTECTED}
    if allowed.get("date_of_birth"):
        allowed["age"] = age_on(_birth(allowed["date_of_birth"]))
    return allowed


def check_photo(raw) -> str:
    """A small JPEG or PNG in base64, as it was sent."""
    text = str(raw or "")
    try:
        data = base64.b64decode(text, validate=True)
    except (binascii.Error, ValueError):
        raise ProfileError("That photo couldn't be read.") from None
    if not (data.startswith(b"\xff\xd8\xff") or data.startswith(b"\x89PNG\r\n\x1a\n")):
        raise ProfileError("Use a JPEG or PNG photo.")
    if len(data) > MAX_PHOTO_BYTES:
        raise ProfileError("That photo is too big.")
    return text


def nameless(name) -> str:
    """A stand-in for a name: the same each time, and nobody can tell whose it is."""
    return "Athlete " + hashlib.sha256(f"athleteiq|{' '.join(str(name or '').split()).casefold()}|{os.getenv('SUPABASE_KEY', '')}".encode()).hexdigest()[:10]
