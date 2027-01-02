"""Changing an athlete's password. No database connection is made."""
import sys
import types
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import bcrypt
from fastapi import Depends, FastAPI
from fastapi.testclient import TestClient

fake_db = types.ModuleType("db")
fake_db.safe_query = None
with patch.dict(sys.modules, {"db": fake_db}):
    from tests.signed_in import as_who, plain
    sys.modules.pop("routes.auth", None)
    from routes import auth
    sys.modules.pop("routes.auth", None)

ROWS = []
ACADEMIES = [
    {"id": "a1", "name": "One", "password": bcrypt.hashpw(b"academy-pass", bcrypt.gensalt(4)).decode()},
    {"id": "a2", "name": "Two", "password": "older-plain-one"},
]


class Query:
    def __init__(self, table):
        self.rows = ACADEMIES if table == "academies" else ROWS
        self.where, self.change = [], None

    def select(self, *_):
        return self

    def update(self, change):
        self.change = change
        return self

    def eq(self, key, value):
        self.where.append((key, value))
        return self

    def execute(self):
        found = [r for r in self.rows if all(r.get(k) == v for k, v in self.where)]
        if self.change:
            for r in found:
                r.update(self.change)
        return types.SimpleNamespace(data=[dict(r) for r in found])


class AthletePasswordTest(unittest.TestCase):
    def setUp(self):
        ROWS[:] = [
            dict(id="1", academy_id="a1", is_deleted=False, name="Asha Rane", sport="Skating"),
            dict(id="2", academy_id="a1", is_deleted=False, name="Bilal Khan", sport="Skating"),
            dict(id="3", academy_id="a2", is_deleted=False, name="Asha Rane", sport="Cricket"),
        ]
        for target, name, value in (
            (auth, "safe_query", lambda fn: fn(types.SimpleNamespace(table=Query))),
            (auth.limiter, "enabled", False),
        ):
            change = patch.object(target, name, value)
            change.start()
            self.addCleanup(change.stop)
        app = FastAPI(dependencies=[Depends(as_who())])
        app.state.limiter = auth.limiter
        app.include_router(auth.router, prefix="/auth")
        self.client = TestClient(app)

    def change(self, current, new, name="Asha Rane", academy="a1"):
        return self.client.post("/auth/athlete-password", json={
            "academy_id": academy, "athlete_name": name,
            "current_password": current, "new_password": new,
        })

    def login(self, password, name="Asha Rane", academy="a1"):
        return self.client.post("/auth/athlete-login", json={
            "academy_id": academy, "athlete_name": name, "password": password,
        }).status_code

    def test_from_the_default_then_again(self):
        answer = self.change("ashar123", "new-pass-one")
        self.assertEqual((answer.status_code, plain(answer)), (200, {"status": "changed"}))
        self.assertTrue(ROWS[0]["password_hash"].startswith("$2"))
        self.assertEqual(self.login("new-pass-one"), 200)
        self.assertEqual(self.login("ashar123"), 401)
        self.assertEqual(self.change("ashar123", "new-pass-two").status_code, 403)
        self.assertEqual(self.change("new-pass-one", "new-pass-two", name=" asha  rane").status_code, 200)
        self.assertEqual(self.login("new-pass-two"), 200)

    def test_nobody_else_is_touched(self):
        self.change("ashar123", "new-pass-one")
        self.assertNotIn("password_hash", ROWS[1])
        self.assertNotIn("password_hash", ROWS[2])
        self.assertEqual(self.login("ashar123", academy="a2"), 200)

    def test_turned_down(self):
        for args, status in (
            (("wrong", "new-pass-one"), 403),
            (("", "new-pass-one"), 403),
            (("bilalk123", "new-pass-one"), 403),
            (("ashar123", "short"), 422),
            (("ashar123", "x" * 80), 422),
            (("ashar123", "ashar123"), 422),
            (("ashar123", "new-pass-one", "Nobody Here"), 403),
            (("ashar123", "new-pass-one", "Asha Rane", "a3"), 403),
        ):
            with self.subTest(args=args):
                self.assertEqual(self.change(*args).status_code, status)
        self.assertFalse(any("password_hash" in r for r in ROWS))


    def reset(self, password="academy-pass", athlete="1", academy="a1"):
        return self.client.post("/auth/athlete-reset", json={
            "academy_id": academy, "athlete_id": athlete, "academy_password": password,
        })

    def test_coach_resets_a_forgotten_password(self):
        self.change("ashar123", "forgotten-one")
        first, second = self.reset().json()["password"], self.reset().json()["password"]
        self.assertNotEqual(first, second)
        self.assertRegex(second, r"^[a-z2-9]{4}-[a-z2-9]{4}$")
        self.assertEqual(self.login(second), 200)
        for old in ("forgotten-one", "ashar123", first):
            self.assertEqual(self.login(old), 401)
        self.assertEqual(self.change(second, "my-own-again").status_code, 200)
        self.assertEqual(self.login("my-own-again"), 200)

    def test_reset_needs_the_academy_password(self):
        for args, status in (
            (dict(password="wrong"), 403),
            (dict(password=""), 403),
            (dict(password="academy-pass", academy="a2"), 403),
            (dict(academy="a3"), 403),
            (dict(athlete="3"), 404),
            (dict(athlete="99"), 404),
        ):
            with self.subTest(args=args):
                self.assertEqual(self.reset(**args).status_code, status)
        self.assertFalse(any("password_hash" in r for r in ROWS))
        self.assertEqual(self.reset(password="older-plain-one", athlete="3", academy="a2").status_code, 200)


if __name__ == "__main__":
    unittest.main()
