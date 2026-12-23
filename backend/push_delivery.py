"""Shared Firebase delivery for reminders and coach alerts."""
import json
import logging
import os

from db import safe_query

log = logging.getLogger(__name__)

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



def send_to_tokens(tokens, title, body, data, channel):
    """Send in batches and remove tokens that Firebase reports as stale."""
    if not tokens:
        return 0
    _firebase()
    from firebase_admin import messaging

    sent = 0
    for offset in range(0, len(tokens), 500):
        batch_tokens = tokens[offset:offset + 500]
        messages = [
            messaging.Message(
                token=token,
                notification=messaging.Notification(title=title, body=body),
                data=data,
                android=messaging.AndroidConfig(
                    priority="high",
                    notification=messaging.AndroidNotification(channel_id=channel),
                ),
            )
            for token in batch_tokens
        ]
        batch = messaging.send_each(messages)
        for token, result in zip(batch_tokens, batch.responses):
            if result.success:
                sent += 1
            elif type(result.exception).__name__ in ("UnregisteredError", "InvalidArgumentError"):
                try:
                    safe_query(lambda sb: sb.table("device_tokens").delete().eq("token", token).execute())
                except Exception:
                    log.warning("Could not remove a stale device token")
    return sent
