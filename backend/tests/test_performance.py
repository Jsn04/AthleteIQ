"""Performance, changing a name and the week so far. No database connection is made."""
import sys
import types
import unittest
from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from unittest.mock import AsyncMock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from fastapi import FastAPI
from fastapi.testclient import TestClient

fake_db = types.ModuleType("db")
fake_db.safe_query = None
fake_db.get_client = lambda: None
MODULES = ("routes.performance", "routes.athletes", "routes.reports", "routes.auth", "routes.ai", "trial")
with patch.dict(sys.modules, {"db": fake_db}):
    for m in MODULES:
        sys.modules.pop(m, None)
    from routes import ai, athletes, auth, performance, reports
    for m in MODULES:
        sys.modules.pop(m, None)

T = {}


class Query:
    def __init__(self, table):
        self.rows, self.where, self.act, self.down = T.setdefault(table, []), [], None, False

    def select(self, *_, **__):
        return self

    def eq(self, k, v):
        self.where.append(lambda r: r.get(k) == v)
        return self

    def is_(self, k, _):
        self.where.append(lambda r: r.get(k) is None)
        return self

    def gte(self, k, v):
        self.where.append(lambda r: str(r.get(k)) >= v)
        return self

    def order(self, _, desc=False):
        self.down = desc
        return self

    def limit(self, _):
        return self

    def insert(self, row):
        self.act = ("insert", row)
        return self

    def update(self, row):
        self.act = ("update", row)
        return self

    def delete(self):
        self.act = ("delete", None)
        return self

    def execute(self):
        found = [r for r in self.rows if all(w(r) for w in self.where)]
        kind, row = self.act or (None, None)
        if kind == "insert":
            found = [{"id": f"n{len(self.rows) + 1}", "created_at": datetime.now(timezone.utc).isoformat(), **row}]
            self.rows += found
        elif kind == "update":
            for r in found:
                r.update(row)
        elif kind == "delete":
            self.rows[:] = [r for r in self.rows if r not in found]
        found = sorted(found, key=lambda r: str(r.get("created_at")), reverse=self.down)
        return types.SimpleNamespace(data=[dict(r) for r in found], count=len(found))


class PerformanceTest(unittest.TestCase):
    def setUp(self):
        T.clear()
        self.renamed = []

        def rpc(name, args):
            self.renamed.append((name, args))
            return types.SimpleNamespace(execute=lambda: None)

        db = types.SimpleNamespace(table=Query, rpc=rpc)
        for target, name, value in (
            (performance, "safe_query", lambda fn: fn(db)),
            (athletes, "safe_query", lambda fn: fn(db)),
            (reports, "safe_query", lambda fn: fn(db)),
            (performance, "require_active_trial", lambda _: None),
            (athletes, "invalidate_ai_cache", lambda *_: None),
            (performance.limiter, "enabled", False),
        ):
            change = patch.object(target, name, value)
            change.start()
            self.addCleanup(change.stop)
        modules = patch.dict(sys.modules, {"routes.auth": auth})
        modules.start()
        self.addCleanup(modules.stop)
        app = FastAPI()
        app.state.limiter = performance.limiter
        app.include_router(performance.router, prefix="/performance")
        app.include_router(athletes.router, prefix="/athletes")
        app.include_router(reports.router, prefix="/reports")
        self.client = TestClient(app)

    def add(self, value, metric="500 m", unit="sec", name="Asha"):
        return self.client.post("/performance?academy_id=a1", json={
            "athlete_name": name, "metric": metric, "value": value, "unit": unit})

    def test_a_shorter_time_is_better(self):
        for v in (52, 51, 50, 48, 47, 46):
            self.assertEqual(self.add(v).status_code, 200)
        self.add(40, metric="Squat", unit="kg")
        self.add(36, metric="squat ", unit="kg")
        self.add(99, name="Bilal")
        got = self.client.get("/performance/Asha?academy_id=a1").json()
        time, squat = (next(r for r in got["results"] if r["metric"].lower().startswith(m)) for m in ("500", "squat"))
        self.assertEqual((time["then"], time["now"], time["best"], time["direction"], len(time["points"])),
                         (51.0, 47.0, 46.0, "better", 6))
        self.assertEqual(time["percent"], 7.8)
        self.assertEqual((squat["direction"], squat["best"], len(squat["points"])), ("worse", 40.0, 2))
        self.assertEqual(self.client.get("/performance/Asha?academy_id=a2").json()["results"], [])
        self.client.delete(f"/performance/{time['points'][-1]['id']}?academy_id=a2")
        self.assertEqual(len(T["performance_logs"]), 9)
        self.client.delete(f"/performance/{time['points'][-1]['id']}?academy_id=a1")
        self.assertEqual(len(T["performance_logs"]), 8)

    def test_bad_results_are_turned_down(self):
        for args in (dict(value="fast"), dict(value=0), dict(value=float("1e9")), dict(value=5, unit="miles"),
                     dict(value=5, metric=" "), dict(value=5, metric="coach rating"), dict(value=5, name="")):
            with self.subTest(args=args):
                self.assertEqual(self.add(**args).status_code, 422)

    def test_ratings_and_weeks(self):
        self.assertIsNone(performance.rating_row("a", "x", None))
        self.assertIsNone(performance.rating_row("a", "x", 6))
        self.assertEqual(performance.rating_row("a", "x", 4)["value"], 4)
        today = date(2026, 12, 24)
        at = lambda d, **k: {"created_at": f"2026-12-{d}T12:00:00", "duration": 60, **k}
        weeks = performance.weeks_of([at(22), at(21), at(15), at(23, attended=False), at(20, duration=0)], today)
        self.assertEqual([(w["sessions"], w["minutes"]) for w in weeks[-2:]], [(1, 60), (2, 120)])
        self.assertEqual((len(weeks), weeks[-1]["week"]), (8, "2026-12-21"))

    def rename(self, name, athlete="1", **more):
        return self.client.patch(f"/athletes/{athlete}?academy_id=a1", json={"name": name, **more})

    def test_a_new_name_takes_everything_along(self):
        T["athletes"] = [
            dict(id="1", academy_id="a1", name="Jinesh", is_deleted=False),
            dict(id="2", academy_id="a1", name="Dummy", is_deleted=False),
            dict(id="3", academy_id="a1", name="Left Long Ago", is_deleted=True),
        ]
        self.assertEqual(self.rename("  Jinesh   Nanal ", goal="Win").status_code, 200)
        self.assertEqual(self.renamed, [("rename_athlete", {
            "p_athlete": "1", "p_academy": "a1", "p_name": "Jinesh Nanal"})])
        me = T["athletes"][0]
        self.assertEqual(me["goal"], "Win")
        self.assertEqual(me["name"], "Jinesh")  # only the database function changes it
        self.assertTrue(auth._is_password(me, "jinesh123"))  # what they signed in with still works
        for name, status in (("dummy", 409), ("left long ago", 409), ("J", 422), ("", 422)):
            with self.subTest(name=name):
                self.assertEqual(self.rename(name).status_code, status)
        self.assertEqual(self.rename("Anybody", athlete="9").status_code, 404)
        self.assertEqual(self.rename("Jinesh", goal="Same").status_code, 200)
        self.assertEqual(len(self.renamed), 1)

    def test_the_week_so_far(self):
        reports._SO_FAR.clear()
        thursday = type("D", (date,), {"today": classmethod(lambda c: c(2026, 12, 24))})
        build = AsyncMock(return_value={"trend_summary": "Good.", "avg_readiness": 8})
        with patch.object(reports, "date", thursday), patch.object(reports, "build_report", build):
            plain = self.client.get("/reports/weekly/Asha?academy_id=a1").json()
            self.assertTrue(plain["week_in_progress"])
            build.assert_not_called()
            for _ in range(2):
                got = self.client.get("/reports/weekly/Asha?academy_id=a1&so_far=true").json()
            self.assertEqual((got["so_far"], got["report_id"], got["week_in_progress"]), ({"day": 4, "of": 7}, None, False))
            self.assertEqual(build.call_count, 1)
        self.assertEqual(T.get("weekly_reports", []), [])

    def test_the_last_answer_of_a_day_counts(self):
        rows = [{"created_at": f"2026-12-{t}", "energy": e} for t, e in
                (("23T03:49:20", 8), ("23T03:16:00", 3), ("22T03:00:00", 7))]
        self.assertEqual([r["energy"] for r in reports.last_of_each_day(rows)], [7, 8])

    def test_the_report_agrees_with_the_dashboard(self):
        now = datetime(2026, 12, 24, 6, tzinfo=timezone.utc)
        rows = [{"created_at": (now - timedelta(days=d)).isoformat(), "duration": 90, "rpe": 8, "intensity": "High"}
                for d in range(1, 15)]
        with patch.dict(sys.modules, {"routes.ai": ai}):
            got = reports.training_load(rows, now)
            self.assertEqual((got["acwr"], got["risk_tier"]), (2.0, "High Risk"))
            self.assertEqual(ai.calculate_readiness(rows, [], [], now)["acwr"], got["acwr"])
            self.assertEqual(reports.training_load(rows[:3], now)["risk_tier"], "No Data")

    def test_the_verdict_on_a_week(self):
        for args, start in (((3.0, -.1, 3.1), "Still low"), ((3.0, -3, 6.0), "Low this week"), ((7.6, -.2, 7.8), "About the same"),
                            ((8, 2, 6), "Much better"), ((7, .6, 6.4), "Doing better"), ((6, -1, 7), "Slightly below"),
                            ((5, -2, 7), "Needs attention"), ((7, 7, 0), "First week"), ((3, 1.6, 1.4), "Much better")):
            with self.subTest(args=args):
                self.assertTrue(reports.week_verdict(*args).startswith(start), reports.week_verdict(*args))

    def test_a_score_without_the_assistant(self):
        self.assertEqual(ai._read_insight("", 71), {})


if __name__ == "__main__":
    unittest.main()
