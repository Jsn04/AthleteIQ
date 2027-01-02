"""Who can see what. The whole server runs, on a made-up database."""
import json
import sys
import time
import types
import unittest
from datetime import datetime, timezone
from pathlib import Path
from unittest.mock import patch

BACKEND = Path(__file__).resolve().parents[1]
if str(BACKEND) not in sys.path:
    sys.path.insert(0, str(BACKEND))

T = {}


class Query:
    def __init__(self, table):
        self.table, self.where, self.op, self.new = table, [], "get", None

    def select(self, *_, **__): return self
    def order(self, *_, **__): return self
    def limit(self, *_): return self
    def range(self, *_): return self
    def gte(self, *_): return self
    def lte(self, *_): return self
    def is_(self, *_): return self
    def in_(self, k, v): self.where.append(lambda r: r.get(k) in v); return self
    def ilike(self, k, v): self.where.append(lambda r: str(r.get(k)).lower() == v.lower()); return self
    def eq(self, k, v): self.where.append(lambda r: r.get(k) == v or str(r.get(k)) == str(v)); return self
    def insert(self, new): self.op, self.new = "add", new; return self
    def upsert(self, new, **_): self.op, self.new = "add", new; return self
    def update(self, new): self.op, self.new = "set", new; return self
    def delete(self): self.op = "cut"; return self

    def execute(self):
        rows = T.setdefault(self.table, [])
        if self.op == "add":
            made = [{"id": f"new{len(rows) + i}", **r} for i, r in enumerate(self.new if isinstance(self.new, list) else [self.new])]
            rows.extend(made)
            return types.SimpleNamespace(data=[dict(r) for r in made])
        hit = [r for r in rows if all(w(r) for w in self.where)]
        if self.op == "set":
            for r in hit:
                r.update(self.new)
        if self.op == "cut":
            T[self.table] = [r for r in rows if r not in hit]
        return types.SimpleNamespace(data=[dict(r) for r in hit])


fake = types.ModuleType("db")
fake.safe_query = lambda fn: fn(types.SimpleNamespace(table=Query, rpc=lambda *_: Query("none")))
fake.get_client = lambda: None
OURS = {p.stem for p in BACKEND.glob("*.py")} | {"routes"}
with patch.dict(sys.modules, {"db": fake}):
    for name in [m for m in sys.modules if m.split(".")[0] in OURS and m != "db"]:
        sys.modules.pop(name)
    try:
        import access
        import main
        import passes
    except ImportError as e:
        raise unittest.SkipTest(f"the whole server needs more than is installed here: {e}")
    LOADED = {m: v for m, v in sys.modules.items() if m.split(".")[0] in OURS}

from fastapi.testclient import TestClient

NOW = datetime.now(timezone.utc).isoformat()
ASHA = {"energy": 5, "sleep": 5, "soreness": 5, "mood": 5}


def every_route():
    return [(m.upper(), path) for path, ways in main.app.openapi()["paths"].items() for m in ways if m != "head"]


class AccessTest(unittest.TestCase):
    def setUp(self):
        import bcrypt
        school = bcrypt.hashpw(b"gate-open-1", bcrypt.gensalt(4)).decode()
        T.clear()
        T["academies"] = [
            dict(id="a1", name="One", email="one@example.test", password=school, plan="paid", academy_type="sport"),
            dict(id="a2", name="Two", email="two@example.test", password=school, plan="paid", academy_type="sport"),
        ]
        T["athletes"] = [
            dict(id="1", academy_id="a1", name="Asha Rane", sport="Cricket", is_deleted=False, phone="9000000001", parent_phone="9000000011", medical_notes="Asthma"),
            dict(id="2", academy_id="a1", name="Bilal Khan", sport="Football", is_deleted=False, phone="9000000002", medical_notes="Knee"),
            dict(id="3", academy_id="a2", name="Asha Rane", sport="Cricket", is_deleted=False, phone="9000000003"),
        ]
        T["checkins"] = [
            dict(id="c1", academy_id="a1", athlete_name="Asha Rane", created_at=NOW, logged_by=None, text_analysis={"mismatch": True}, **ASHA),
            dict(id="c2", academy_id="a1", athlete_name="Bilal Khan", created_at=NOW, logged_by=None, **ASHA),
        ]
        T["injury_logs"] = [dict(id="i1", academy_id="a1", athlete_name="Bilal Khan", body_part="Knee", status="active"),
                            dict(id="i2", academy_id="a2", athlete_name="Asha Rane", body_part="Ankle", status="active")]
        T["messages"] = [dict(id="m1", academy_id="a1", athlete_name="Bilal Khan", sender="athlete", text="private", read=False, created_at=NOW)]
        T["weekly_reports"] = [dict(id="w2", academy_id="a2", report_data={"athlete_name": "Asha Rane"}, coach_note="")]
        passes.forget()
        for target, name, value in ((main.limiter, "enabled", False),):
            change = patch.object(target, name, value)
            change.start()
            self.addCleanup(change.stop)
        loaded = patch.dict(sys.modules, {**LOADED, "db": fake})
        loaded.start()
        self.addCleanup(loaded.stop)
        self.api = TestClient(main.app, raise_server_exceptions=False)
        self.gate = self.post("/auth/academy-login", None, email="one@example.test", password="gate-open-1").json()["pass"]
        self.coach = self.post("/auth/coach-login", self.gate, academy_id="a1", password="admin123").json()["pass"]
        self.asha = self.post("/auth/athlete-login", self.gate, academy_id="a1", athlete_name="Asha Rane", password="ashar123").json()["pass"]
        self.parent = self.post("/auth/parent-login", self.gate, academy_id="a1", athlete_name="asha rane", code=passes.parent_code("a1", "1")).json()["pass"]

    def call(self, method, path, token=None, **more):
        return self.api.request(method, path, headers={"Authorization": f"Bearer {token}"} if token else {}, **more)

    def get(self, path, token=None):
        return self.call("GET", path, token)

    def post(self, path, token=None, **body):
        return self.call("POST", path, token, json=body)

    # ── nothing is left open ────────────────────────────────────────────────

    def test_every_address_has_a_rule_and_every_rule_an_address(self):
        self.assertEqual({f"{m} {p}" for m, p in every_route()}, set(access.RULES))

    def test_an_address_falls_under_its_own_rule(self):
        for method, path in every_route():
            real = path.replace("{", "").replace("}", "")
            self.assertEqual(access.rule_for(method, real), f"{method} {path}")
        self.assertEqual(access.rule_for("GET", "/messages/threads"), "GET /messages/threads")
        self.assertEqual(access.rule_for("HEAD", "/health"), "GET /health")
        for path in ("/athletes/", "/athletes/1/photo/x", "/health/x", "/nope", ""):
            self.assertIsNone(access.rule_for("GET", path), path)

    def test_a_stranger_gets_nothing_anywhere(self):
        for method, path in every_route():
            if access.RULES[f"{method} {path}"] is access.PUBLIC:
                continue
            real = path.replace("{athlete_name}", "Asha Rane").replace("{athlete_id}", "1").replace("{", "").replace("}", "")
            for token in (None, "nonsense", "a.b", self.coach[:-2] + "xx"):
                r = self.call(method, f"{real}?academy_id=a1", token, json={"academy_id": "a1", "athlete_name": "Asha Rane"} if method != "GET" else None)
                self.assertEqual((r.status_code, r.json()), (401, {"detail": access.SIGN_IN}), f"{method} {real}")

    def test_another_academys_coach_gets_nothing_here(self):
        gate = self.post("/auth/academy-login", None, email="two@example.test", password="gate-open-1").json()["pass"]
        other = self.post("/auth/coach-login", gate, academy_id="a2", password="admin123").json()["pass"]
        self.assertEqual(self.post("/auth/coach-login", gate, academy_id="a1", password="admin123").status_code, 403)
        for path in ("/athletes", "/wellness", "/messages/threads", "/injuries/Bilal Khan", "/athletes/1/photo"):
            self.assertEqual(self.get(f"{path}?academy_id=a1", other).status_code, 403, path)
        self.assertEqual(self.post("/attendance", other, academy_id="a1", athlete_name="Asha Rane", status="absent").status_code, 403)
        # A record number from elsewhere changes nothing there.
        self.call("PATCH", "/injuries/i1", other, json={"status": "healed"})
        self.assertEqual(T["injury_logs"][0]["status"], "active")
        self.call("PATCH", "/reports/weekly/w2/note", self.coach, json={"coach_note": "hello"})
        self.assertEqual(T["weekly_reports"][0]["coach_note"], "")
        self.assertEqual(self.get("/auth/parent-code/3", self.coach).status_code, 404)

    # ── what each person sees ───────────────────────────────────────────────

    def test_the_coach_sees_the_whole_squad(self):
        self.assertEqual(len(self.get("/athletes?academy_id=a1", self.coach).json()), 2)
        self.assertEqual(len(self.get("/wellness?academy_id=a1", self.coach).json()), 2)
        self.assertEqual(self.get("/injuries/Bilal Khan?academy_id=a1", self.coach).json()[0]["body_part"], "Knee")

    def test_an_athlete_sees_only_themselves(self):
        for token in (self.asha, self.parent):
            mine = self.get("/athletes?academy_id=a1", token).json()
            self.assertEqual([a["name"] for a in mine], ["Asha Rane"])
            self.assertEqual([c["athlete_name"] for c in self.get("/wellness?academy_id=a1", token).json()], ["Asha Rane"])
            self.assertEqual(self.get("/wellness/history/Asha Rane?academy_id=a1", token).status_code, 200)
            for path in ("/wellness/history/Bilal Khan", "/injuries/Bilal Khan", "/messages/Bilal Khan", "/vitals/Bilal Khan", "/ai/insights/Bilal Khan",
                         "/ai/injury-risk/Bilal Khan", "/performance/Bilal Khan", "/reports/weekly/Bilal Khan", "/attendance/Bilal Khan", "/athletes/2/photo"):
                self.assertEqual(self.get(f"{path}?academy_id=a1", token).status_code, 403, path)
            for path in ("/messages/threads", "/ai/squad-scores", "/performance", "/attendance/today", "/wellness/all", "/auth/parent-code/1"):
                self.assertEqual(self.get(f"{path}?academy_id=a1", token).status_code, 403, path)

    def test_an_athlete_cannot_act_for_somebody_else(self):
        self.assertEqual(self.post("/wellness?academy_id=a1", self.asha, athlete_name="Bilal Khan", **ASHA).status_code, 403)
        self.assertEqual(self.post("/messages?academy_id=a1", self.asha, athlete_name="Bilal Khan", sender="athlete", text="hi").status_code, 403)
        self.assertEqual(self.post("/messages?academy_id=a1", self.asha, athlete_name="Asha Rane", sender="coach", text="hi").status_code, 403)
        self.assertEqual(self.call("PATCH", "/athletes/2?academy_id=a1", self.asha, json={"phone": "9111111111"}).status_code, 403)
        self.assertEqual(self.call("DELETE", "/athletes/1?academy_id=a1", self.asha).status_code, 403)
        self.assertEqual(self.post("/messages?academy_id=a1", self.asha, athlete_name="Asha Rane", sender="athlete", text="hi").status_code, 200)

    def test_a_check_in_only_says_what_an_athlete_can_say(self):
        r = self.post("/wellness?academy_id=a1", self.asha, athlete_name="Asha Rane", logged_by="trainer", created_at="2020-01-01", id="c2", **ASHA)
        self.assertEqual(r.status_code, 200)
        self.assertEqual(set(T["checkins"][-1]) & {"logged_by", "created_at"}, set())
        self.assertNotEqual(T["checkins"][-1]["id"], "c2")

    def test_a_parent_looks_and_changes_nothing(self):
        for method, path in every_route():
            rule = access.RULES[f"{method} {path}"]
            if method != "GET" and rule is not access.PUBLIC and "parent" in rule["who"]:
                self.assertIn(path, ("/assistant/ask", "/reports/weekly/{report_id}/pdf"))
        self.assertEqual(self.post("/wellness?academy_id=a1", self.parent, athlete_name="Asha Rane", **ASHA).status_code, 403)
        self.assertEqual(self.get("/messages/Asha Rane?academy_id=a1", self.parent).status_code, 403)

    def test_what_was_read_into_their_words_is_for_the_coach(self):
        self.assertIn("text_analysis", self.get("/wellness/history/Asha Rane?academy_id=a1", self.coach).json()["history"][0])
        for token in (self.asha, self.parent):
            self.assertNotIn("text_analysis", self.get("/wellness/history/Asha Rane?academy_id=a1", token).json()["history"][0])

    def test_the_academys_own_pass_shows_numbers_and_no_names(self):
        for path in ("/athletes", "/wellness"):
            said = json.dumps(self.get(f"{path}?academy_id=a1", self.gate).json())
            self.assertEqual(said.count("Athlete "), 2, path)
            for secret in ("Asha", "Bilal", "9000", "Asthma", "energy"):
                self.assertNotIn(secret, said, path)
        self.assertEqual(self.get("/wellness/history/Asha Rane?academy_id=a1", self.gate).status_code, 403)

    # ── signing in and out ──────────────────────────────────────────────────

    def test_signing_in_needs_the_academy_first(self):
        for path, body in (("/auth/coach-login", dict(password="admin123")), ("/auth/athlete-login", dict(password="ashar123", athlete_name="Asha Rane"))):
            self.assertEqual(self.post(path, None, academy_id="a1", **body).status_code, 401, path)

    def test_a_parent_needs_their_childs_code(self):
        code = passes.parent_code("a1", "1")
        self.assertEqual(self.get("/auth/parent-code/1", self.coach).json(), {"code": code})
        self.assertRegex(code, r"^[A-HJKMNP-Z2-9]{6}$")
        ask = lambda name, typed: self.post("/auth/parent-login", None, academy_id="a1", athlete_name=name, code=typed)
        self.assertEqual(ask("Asha Rane", f" {code[:3].lower()}-{code[3:]} ").json()["athlete_name"], "Asha Rane")
        for name, typed in (("Asha Rane", ""), ("Asha Rane", "AAAAAA"), ("Bilal Khan", code), ("Nobody", code), ("Asha Rane", passes.parent_code("a2", "3"))):
            self.assertEqual(ask(name, typed).status_code, 401, (name, typed))

    def test_changing_a_password_signs_the_others_out(self):
        r = self.post("/auth/coach-password", self.coach, academy_id="a1", current_password="admin123", new_password="blue-cones-88")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(self.get("/athletes?academy_id=a1", self.coach).status_code, 401)
        self.assertEqual(self.get("/athletes?academy_id=a1", r.json()["pass"]).status_code, 200)
        r = self.post("/auth/athlete-password", self.asha, academy_id="a1", athlete_name="Asha Rane", current_password="ashar123", new_password="green-bats-77")
        self.assertEqual(self.get("/athletes?academy_id=a1", self.asha).status_code, 401)
        self.assertEqual(self.get("/athletes?academy_id=a1", r.json()["pass"]).status_code, 200)
        self.assertEqual(self.get("/athletes?academy_id=a1", self.parent).status_code, 200)

    def test_somebody_who_left_is_signed_out(self):
        self.call("DELETE", "/athletes/1?academy_id=a1", self.coach)
        for token in (self.asha, self.parent):
            self.assertEqual(self.get("/athletes?academy_id=a1", token).status_code, 401)

    def test_a_pass_runs_out_and_cannot_be_changed(self):
        with patch.object(time, "time", return_value=time.time() + 61 * 86400):
            self.assertEqual(self.get("/athletes?academy_id=a1", self.coach).status_code, 401)
        import base64
        text, _, sign = self.asha.partition(".")
        body = json.loads(base64.urlsafe_b64decode(text + "=" * (-len(text) % 4)))
        body.update(r="coach", k="head")
        forged = base64.urlsafe_b64encode(json.dumps(body).encode()).decode().rstrip("=")
        self.assertEqual(self.get("/athletes?academy_id=a1", f"{forged}.{sign}").status_code, 401)


if __name__ == "__main__":
    unittest.main()
