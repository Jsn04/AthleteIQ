"""Daily check-in reminder.

Run once an evening (cron, Render job, whatever):
    python -m reminders

Sends only to athletes who have not checked in today. Reminding someone who
already answered is the fastest way to get the app muted, and a muted app is
the same as a deleted one.

Needs a Firebase service account. Put the JSON somewhere the process can read
and set GOOGLE_APPLICATION_CREDENTIALS to its path, or paste the file's
contents into FIREBASE_CREDENTIALS_JSON.
"""
import json
import logging
import os
from datetime import datetime, timezone

from dotenv import load_dotenv

load_dotenv()

from db import safe_query  # noqa: E402  (needs the env loaded first)

log = logging.getLogger(__name__)

TITLE = "How did today go?"
BODY = "Four quick questions, about twenty seconds."


def _firebase():
    import firebase_admin
    from firebase_admin import credentials

    if firebase_admin._apps:
        return

    raw = os.getenv("FIREBASE_CREDENTIALS_JSON")
    if raw:
        cred = credentials.Certificate(json.loads(raw))
    else:
        path = os.getenv("GOOGLE_APPLICATION_CREDENTIALS")
        if not path:
            raise RuntimeError(
                "No Firebase credentials. Set FIREBASE_CREDENTIALS_JSON or "
                "GOOGLE_APPLICATION_CREDENTIALS."
            )
        cred = credentials.Certificate(path)
    firebase_admin.initialize_app(cred)


def _checked_in_today() -> set[tuple[str, str]]:
    """(academy_id, lowercased athlete name) for everyone already done today."""
    now = datetime.now(timezone.utc)
    start = now.replace(hour=0, minute=0, second=0, microsecond=0).isoformat()
    rows = safe_query(
        lambda sb: sb.table("checkins")
        .select("academy_id, athlete_name")
        .gte("created_at", start)
        .execute().data
    ) or []
    return {
        (r["academy_id"], (r.get("athlete_name") or "").strip().lower())
        for r in rows
    }


def send() -> dict:
    _firebase()
    from firebase_admin import messaging

    devices = safe_query(
        lambda sb: sb.table("device_tokens")
        .select("token, academy_id, athlete_name")
        .execute().data
    ) or []
    done = _checked_in_today()

    targets = [
        d for d in devices
        if (d["academy_id"], d["athlete_name"].strip().lower()) not in done
    ]
    if not targets:
        return {"sent": 0, "skipped": len(devices), "stale_removed": 0}

    stale: list[str] = []
    sent = 0
    # send_each handles a list in one call and reports per-token outcomes.
    messages = [
        messaging.Message(
            token=d["token"],
            notification=messaging.Notification(title=TITLE, body=BODY),
            android=messaging.AndroidConfig(priority="high"),
        )
        for d in targets
    ]
    batch = messaging.send_each(messages)
    for device, result in zip(targets, batch.responses):
        if result.success:
            sent += 1
            continue
        # An uninstalled app leaves a token behind forever unless we drop it.
        name = type(result.exception).__name__ if result.exception else ""
        if "Unregistered" in name or "InvalidArgument" in name:
            stale.append(device["token"])

    for token in stale:
        try:
            safe_query(
                lambda sb, t=token: sb.table("device_tokens")
                .delete().eq("token", t).execute()
            )
        except Exception as e:
            log.error("could not drop stale token: %s", e)

    return {"sent": sent, "skipped": len(devices) - len(targets),
            "stale_removed": len(stale)}


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO)
    print(send())
