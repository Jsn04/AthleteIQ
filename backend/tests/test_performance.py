"""Performance, changing a name and the week so far. No database connection is made."""
import asyncio
import sys
import types
import unittest
from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from unittest.mock import AsyncMock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from fastapi import Depends, FastAPI
from fastapi.testclient import TestClient

import note_sentiment

fake_db = types.ModuleType("db")
fake_db.safe_query = None
fake_db.get_client = lambda: None
MODULES = ("routes.performance", "routes.athletes", "routes.reports", "routes.auth", "routes.ai", "trial")
with patch.dict(sys.modules, {"db": fake_db}):
    from tests.signed_in import as_who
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
        self.down = self.down or desc
        return self

    def range(self, a, b):
        self.part = slice(a, b + 1)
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
            new = row if isinstance(row, list) else [row]
            found = [{"id": f"n{len(self.rows) + i}", "created_at": datetime.now(timezone.utc).isoformat(), **r}
                     for i, r in enumerate(new, 1)]
            self.rows += found
        elif kind == "update":
            for r in found:
                r.update(row)
        elif kind == "delete":
            self.rows[:] = [r for r in self.rows if r not in found]
        found = sorted(found, key=lambda r: str(r.get("created_at")), reverse=self.down)
        found = found[getattr(self, "part", slice(None))]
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
        modules = patch.dict(sys.modules, {"routes.auth": auth, "routes.ai": ai})
        modules.start()
        self.addCleanup(modules.stop)
        app = FastAPI(dependencies=[Depends(as_who())])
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

    def test_the_tone_of_a_note(self):
        good = ("Excellent agility and footwork control", "No pain today, moved well", "Did not look tired at all",
                "Started slow but finished strong", "Best session this month, strong finish")
        bad = ("Legs very sore, looked tired from the first lap", "Good session but complained of knee pain",
               "Not sharp today", "Sat out. Ankle swollen", "Knee still not better")
        for note in good:
            self.assertGreater(note_sentiment.read(note), 0, note)
        for note in bad:
            self.assertLess(note_sentiment.read(note), 0, note)
        for note in ("PB in 500m", "Not bad today", "Aaj accha tha", "Khup chan session", "Worked hard on crossovers", "Not tired at all"):
            self.assertGreater(note_sentiment.read(note), 0, note)
        for note in ("Bad session", "Worst session in weeks", "Fell twice, looked scared", "Lost balance on corner 3", "Did not hold form",
                     "Needs improvement", "Needs to push harder", "No energy today", "Didn't listen", "Ghutne mein dard", "Not good"):
            self.assertLess(note_sentiment.read(note), 0, note)
        for note in ("Did 20 laps", "Sprint + technique block", "Regular session"):
            self.assertEqual(note_sentiment.read(note), 0, note)
        self.assertGreater(note_sentiment.read("Slightly tired"), note_sentiment.read("Tired"))
        self.assertEqual(note_sentiment.read("Light laps before the weekend"), 0)
        self.assertIsNone(note_sentiment.read(""))

    def test_the_assistant_reads_all_notes_in_one_request(self):
        ask = AsyncMock(return_value='{"scores": [0.8, -2, "x"]}')
        llm = types.SimpleNamespace(call_llm=ask)
        with patch.dict(sys.modules, {"llm": llm}):
            self.assertEqual(asyncio.run(note_sentiment.ask(["a", "b", "c"])), [0.8, -1.0, None])
            self.assertEqual(ask.call_count, 1)
            ask.return_value = "AI coach is resting"
            self.assertEqual(asyncio.run(note_sentiment.ask(["a", "b"])), [None, None])
            ask.return_value = '{"scores": [1]}'
            self.assertEqual(asyncio.run(note_sentiment.ask(["a", "b"])), [None, None])

    def history(self, times, notes, feel):
        now = datetime.now(timezone.utc)
        ago = lambda d: (now - timedelta(days=d)).isoformat()
        T["performance_logs"] = [dict(id=f"t{i}", academy_id="a1", athlete_name="Asha", metric="500 m", value=v, unit="sec",
                                      lower_is_better=True, created_at=ago(7 * (len(times) - i))) for i, v in enumerate(times)]
        T["training_logs"] = [dict(academy_id="a1", athlete_name="Asha", coach_notes=n, duration=60, created_at=ago(2 * (len(notes) - i)))
                              for i, n in enumerate(notes)]
        T["checkins"] = [dict(academy_id="a1", athlete_name="Asha", energy=e, sleep=e, soreness=11 - e, mood=e, created_at=ago(len(feel) - i))
                         for i, e in enumerate(feel)]

    def see(self, view="coach"):
        return self.client.get(f"/performance/Asha?academy_id=a1&view={view}").json()["picture"]

    def test_the_picture_tells_a_tired_athlete_from_one_who_needs_practice(self):
        up, down = [52, 51, 50, 49, 48, 47], [47, 48, 49, 50, 51, 52]
        fine, sore = ["Strong, sharp session"] * 8, ["Sore and tired, struggled"] * 8
        for times, notes, feel, title, level in (
            (up, fine, [8] * 10, "Improving", "green"),
            (up, sore, [3] * 10, "Steady, but running low", "yellow"),
            (up, fine, [3] * 10, "Improving, but at a cost", "yellow"),
            (down, sore, [3] * 10, "Slipping, and worn out", "red"),
            (down, fine, [8] * 10, "Mixed signs", "yellow"),
            ([50] * 6, [], [8] * 10, "Holding steady", "green"),
            ([50] * 6, [], [4] * 10, "Steady, but running low", "yellow"),
            # Notes weigh more than one slower time.
            ([50, 50.8], fine, [8] * 10, "Improving", "green"),
            ([], [], [8] * 10, "Feeling good", "green"),
            (down, [], [], "Slipping", "yellow"),
            # The coach's notes are enough on their own.
            ([], fine, [], "Improving", "green"),
            ([], sore, [8] * 10, "Slipping, but not tired", "yellow"),
            ([], sore, [3] * 10, "Slipping, and worn out", "red"),
            ([], ["Worked on corners"] * 8, [8] * 10, "Holding steady", "green"),
        ):
            with self.subTest(title=title):
                self.history(times, notes, feel)
                got = self.see()
                self.assertEqual((got["title"], got["level"]), (title, level))
        self.history([], [], [])
        self.assertIsNone(self.see())

    def test_a_high_injury_risk_is_never_told_to_carry_on(self):
        good = [{"direction": "better", "level": "green", "text": "", "points": [], "signal": 0}] * 3
        for way in (1, 0, -1):
            timing = {**good[0], "signal": way}
            good[1] = {**good[1], "signal": way}
            for you in (False, True):
                got = performance.picture(timing, good[1], good[2], you, at_risk=True)
                self.assertNotEqual(got["level"], "green")
                self.assertIn("a high injury risk shows it", got["text"])
                self.assertNotIn("Keep the training", got["text"])
        # A load that jumped, though they say they feel fine.
        self.history([52, 51, 50, 49, 48, 47], [], [8] * 10)
        T["training_logs"] = [dict(academy_id="a1", athlete_name="Asha", coach_notes="Knee pain, limping, pulled out" if d < 3 else "", rpe=9,
                                   intensity="High", duration=150 if d < 6 else 45,
                                   created_at=(datetime.now(timezone.utc) - timedelta(days=d, hours=2)).isoformat()) for d in range(13, -1, -1)]
        T["checkins"] = [{**c, "energy": 9, "sleep": 3, "soreness": 8} for c in T["checkins"]]
        self.assertNotEqual(self.see()["level"], "green")
        self.assertIn("a high injury risk", self.see()["text"])

    def test_the_whole_team_agrees_with_each_page(self):
        now = datetime.now(timezone.utc)
        T["athletes"] = [dict(id=str(i), academy_id="a1", name=n, sport="Skating", is_deleted=n == "Gone")
                         for i, n in enumerate(("Asha", "Bilal", "Chitra", "Dev", "Gone"))]
        times = {"Asha": (52, 50), "Bilal": (50, 52), "Chitra ": (50, 50), "Dev": (50,), "Gone": (50, 40)}
        T["performance_logs"] = [
            dict(id=f"{n}{i}", academy_id="a1", athlete_name=n, metric="500 m", unit="sec", value=v, lower_is_better=True,
                 created_at=(now - timedelta(days=20 - 7 * i)).isoformat()) for n, vs in times.items() for i, v in enumerate(vs)]
        # More rows than the database hands out in one go.
        T["checkins"] = [dict(id=i, academy_id="a1", athlete_name="Bilal" if i % 2 else "Asha", energy=8, sleep=8, soreness=2, mood=8,
                              created_at=(now - timedelta(minutes=30 * i)).isoformat()) for i in range(2300)]
        got = self.client.get("/performance?academy_id=a1").json()
        by = {t["name"]: t for t in got["team"]}
        self.assertEqual({n: t["group"] for n, t in by.items()},
                         {"Asha": "improving", "Bilal": "slipping", "Chitra": "steady", "Dev": "none"})
        self.assertEqual(by["Asha"]["headline"], "500 m: 3.8% faster.")
        self.assertEqual(got["measured"], [{"metric": "500 m", "unit": "sec", "count": 4}])
        self.assertEqual(len(performance._whole_team("checkins", "a1", 63)["asha"]), 1150)
        for n in ("Asha", "Bilal"):
            one = self.client.get(f"/performance/{n}?academy_id=a1").json()["picture"]
            self.assertEqual((one["title"], one["level"]), (by[n]["title"], by[n]["level"]))
        self.assertEqual(self.client.get("/performance?academy_id=a2").json()["team"], [])

    def test_sitting_out_is_not_a_bad_session(self):
        day = lambda d, note, **k: {"coach_notes": note, "created_at": f"2026-12-{d:02d}T12:00:00", **k}
        good = [day(d, "Strong session, held form") for d in range(1, 7)]
        before = performance.notes_part(good, {})
        after = performance.notes_part(good + [day(8, "Sat out. Exams"), day(9, "Sat out."), day(10, "Fever", attended=False)], {})
        self.assertEqual((before["text"], before["signal"]), (after["text"], after["signal"]))
        self.assertIsNone(performance.notes_part([day(1, "Sat out."), day(2, "Sat out. Knee")], {}))

    def test_wellness_nudges_but_does_not_decide(self):
        part = lambda v: {"signal": v}
        self.assertEqual(performance.direction_of(None, None, part(1)), (None, 0.0))
        self.assertEqual(performance.direction_of(None, part(.1), part(1))[0], "same")
        self.assertEqual(performance.direction_of(None, part(.6), part(-1))[0], "better")
        self.assertEqual(performance.direction_of(part(-1), part(.9), None)[0], "better")
        self.assertEqual(performance.direction_of(part(-1), part(.1), None)[0], "worse")

    def test_a_result_with_a_session_is_optional_and_checked(self):
        row = performance.result_row("a1", "Asha", {"metric": " 500  m", "value": "47.2", "unit": "sec"})
        self.assertEqual((row["metric"], row["value"], row["lower_is_better"]), ("500 m", 47.2, True))
        for bad in (None, {}, "x", {"metric": "500 m", "value": "", "unit": "sec"}, {"metric": "", "value": 5, "unit": "kg"},
                    {"metric": "500 m", "value": 5, "unit": "miles"}):
            self.assertIsNone(performance.result_row("a1", "Asha", bad))

    def test_timing_the_squad_saves_everybody_or_nobody(self):
        send = lambda results, **k: self.client.post("/performance/squad?academy_id=a1", json={
            "metric": "500 m", "unit": "sec", "results": results, **k}).status_code
        two = [{"athlete_name": "Asha", "value": 47.2}, {"athlete_name": " Bilal ", "value": 51}]
        self.assertEqual(send([two[0], {"athlete_name": "Dev", "value": "fast"}]), 422)
        for bad in ([], None, [{"value": 5}], ["x" and {}]):
            self.assertEqual(send(bad), 422)
        self.assertEqual((send(two, unit="miles"), send(two, metric="Coach rating")), (422, 422))
        self.assertEqual(T.get("performance_logs", []), [])
        self.assertEqual(send(two), 200)
        self.assertEqual([(r["athlete_name"], r["value"], r["lower_is_better"]) for r in T["performance_logs"]],
                         [("Asha", 47.2, True), ("Bilal", 51.0, True)])

    def test_the_report_has_a_line_about_results(self):
        self.history([52, 51, 50, 49, 48, 47], [], [])
        with patch.dict(sys.modules, {"routes.performance": performance}):
            self.assertEqual(reports._timed_results("Asha", "a1"), "500 m: 5.9% faster.")
            self.assertEqual(reports._timed_results("Nobody", "a1"), "")

    def test_what_the_coach_wrote_is_not_shown_to_the_athlete(self):
        self.history([47, 48, 49, 50, 51, 52], ["Sore and tired, struggled"] * 8, [3] * 10)
        self.assertEqual([p["key"] for p in self.see()["parts"]], ["notes", "timing", "wellness"])
        mine = self.see("athlete")
        self.assertEqual([p["key"] for p in mine["parts"]], ["timing", "wellness"])
        self.assertNotIn("coach", mine["text"].lower())
        self.assertIn("you are run down", mine["text"])

    def test_the_assistants_reading_replaces_the_quick_one_and_is_never_a_result(self):
        self.history([], ["Sore and tired, struggled"] * 4, [])
        before = self.see()["parts"][0]["points"]
        rows = [{"athlete_name": "Asha", "coach_notes": "Sore and tired, struggled"}, {"athlete_name": "Asha", "coach_notes": ""}]
        with patch.object(note_sentiment, "ask", AsyncMock(return_value=[0.9])):
            asyncio.run(performance.read_notes("a1", rows))
        T["performance_logs"][-1]["created_at"] = T["training_logs"][-1]["created_at"]
        got = self.client.get("/performance/Asha?academy_id=a1").json()
        self.assertEqual((before[-1], got["picture"]["parts"][0]["points"][-1]), (-1.0, 0.9))
        self.assertEqual(got["results"], [])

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
