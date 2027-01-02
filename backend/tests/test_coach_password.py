"""Signing in as a coach, and choosing a password. No database connection is made."""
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

ACADEMIES, ATHLETES = [], []
MISSING = [False]  # whether the new column has been added yet


class Query:
    def __init__(self, table):
        self.rows = ACADEMIES if table == "academies" else ATHLETES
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
        if self.change and MISSING[0]:
            raise RuntimeError("PGRST204: Could not find the 'coach_passwords' column")
        found = [r for r in self.rows if all(r.get(k) == v for k, v in self.where)]
        for r in found if self.change else ():
            r.update(self.change)
        return types.SimpleNamespace(data=[dict(r) for r in found])


class CoachPasswordTest(unittest.TestCase):
    def setUp(self):
        academy = bcrypt.hashpw(b"shared-by-all", bcrypt.gensalt(4)).decode()
        # The second academy is from before the column existed.
        ACADEMIES[:] = [dict(id="a1", name="One", password=academy, coach_passwords={}), dict(id="a2", name="Two", password="old-plain-one")]
        ATHLETES[:] = [dict(academy_id="a1", is_deleted=False, sport=s) for s in ("Skating", "Table Tennis", "Skating")]
        MISSING[0] = False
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

    def login(self, password, academy="a1"):
        return self.client.post("/auth/coach-login", json=dict(academy_id=academy, password=password))

    def change(self, current, new, sport="", academy="a1"):
        return self.client.post("/auth/coach-password", json=dict(academy_id=academy, current_password=current, new_password=new, coach_sport=sport))

    def test_the_first_password_works_until_it_is_changed(self):
        for academy in ("a1", "a2"):
            self.assertEqual(plain(self.login(" Admin123 ", academy)), {"coach_sport": "", "first_password": True})
        self.assertEqual(self.change("admin123", "edges-and-crossovers").status_code, 200)
        self.assertEqual(plain(self.login("edges-and-crossovers")), {"coach_sport": "", "first_password": False})
        self.assertEqual(self.login("admin123").status_code, 401)
        # Another academy is not affected.
        self.assertEqual(self.login("admin123", "a2").status_code, 200)
        self.assertEqual(self.login("edges-and-crossovers", "a2").status_code, 401)

    def test_a_coach_of_one_sport_is_named_as_the_academy_spells_it(self):
        self.assertEqual(plain(self.login("skatingcoach123")), {"coach_sport": "Skating", "first_password": True})
        self.assertEqual(self.login("Table Tennis coach123").json()["coach_sport"], "Table Tennis")
        self.assertEqual(self.login("cricketcoach123").json()["coach_sport"], "Cricket")

    def test_changing_the_head_password_shuts_the_ready_made_ones(self):
        self.change("admin123", "edges-and-crossovers")
        self.assertEqual(self.login("skatingcoach123").status_code, 401)
        # The head coach gives that coach one of their own.
        self.assertEqual(self.change("edges-and-crossovers", "blue-cones-88", "Skating").status_code, 200)
        self.assertEqual(plain(self.login("blue-cones-88")), {"coach_sport": "Skating", "first_password": False})
        # Who can then change it, but not the head coach's or another sport's.
        self.assertEqual(self.change("blue-cones-88", "red-cones-99", "Skating").status_code, 200)
        self.assertEqual(self.change("red-cones-99", "mine-now-77").status_code, 403)
        self.assertEqual(self.change("red-cones-99", "mine-now-77", "Table Tennis").status_code, 403)
        self.assertEqual(self.login("edges-and-crossovers").status_code, 200)

    def test_the_academys_password_opens_nothing_here(self):
        self.assertEqual(self.login("shared-by-all").status_code, 401)
        self.assertEqual(self.change("shared-by-all", "mine-now-77").status_code, 403)

    def test_weak_choices_are_refused_in_plain_words(self):
        for new, said in (("short", "at least 8"), ("admin123", "first password"), ("SkatingCoach123", "first password"),
                          ("shared-by-all", "athletes know")):
            r = self.change("admin123", new)
            self.assertEqual(r.status_code, 422, new)
            self.assertIn(said, r.json()["detail"])
        self.change("admin123", "edges-and-crossovers")
        self.assertIn("aren't using already", self.change("edges-and-crossovers", "edges-and-crossovers").json()["detail"])
        self.assertIn("Another coach", self.change("edges-and-crossovers", "edges-and-crossovers", "Skating").json()["detail"])

    def test_wrong_and_blank_passwords(self):
        for typed in ("", "   ", "admin", "coach123", "admin1234", "123coach123"):
            self.assertEqual(self.login(typed).status_code, 401, typed)
        self.assertEqual(self.change("wrong-one", "edges-and-crossovers").status_code, 403)
        self.assertEqual(self.login("admin123", "nope").status_code, 404)

    def test_only_a_hash_is_kept_and_nothing_is_sent_back(self):
        r = self.change("admin123", "edges-and-crossovers")
        self.assertEqual(plain(r), {"status": "changed"})
        kept = ACADEMIES[0]["coach_passwords"]
        self.assertEqual(list(kept), ["head"])
        self.assertTrue(kept["head"].startswith("$2"))

    def test_before_the_column_exists_it_says_so(self):
        MISSING[0] = True
        self.assertEqual(self.login("admin123").status_code, 200)
        r = self.change("admin123", "edges-and-crossovers")
        self.assertEqual((r.status_code, "switched on" in r.json()["detail"]), (503, True))


if __name__ == "__main__":
    unittest.main()
