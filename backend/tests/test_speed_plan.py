"""The speed skating session planner. No database connection is made."""
import random
import sys
import types
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from fastapi import FastAPI
from fastapi.testclient import TestClient

import speed_plan as sp

fake_db = types.ModuleType("db")
fake_db.safe_query = None
fake_db.get_client = lambda: None
with patch.dict(sys.modules, {"db": fake_db}):
    for m in ("routes.session_planner", "trial"):
        sys.modules.pop(m, None)
    from routes import session_planner
    for m in ("routes.session_planner", "trial"):
        sys.modules.pop(m, None)

PAGE = Path(__file__).resolve().parents[2] / "frontend" / "public" / "speed-skating"
SETS = [["off"], ["stride"], ["corner"], ["start"], ["stride", "corner"], ["corner", "start"], ["stride", "corner", "start"]]


def every_plan():
    for parts in SETS:
        for level in sp.LEVELS:
            for minutes in sp.DURATIONS:
                for race in ("no_match", "match_3plus", "match_tomorrow", "match_today"):
                    for seed in range(8):
                        yield parts, level, minutes, race, sp.build({"parts": parts, "level": level}, minutes, race, [], random.Random(seed))


class Library(unittest.TestCase):
    def test_every_drill_is_complete_and_has_its_lesson(self):
        self.assertEqual(len(sp.DRILLS), 49)
        for key, d in sp.DRILLS.items():
            self.assertTrue((PAGE / "drills" / f"{key}.json").exists(), key)
            self.assertTrue((PAGE / "thumbs" / f"{key}.jpg").exists(), key)
            for level in sp.LEVELS:
                dose = d["coach"]["dose"]
                self.assertTrue(dose[level]["sets"] and dose[level]["work"] and dose[level]["rest"] and dose["minutes"][level], key)

    def test_the_public_page_holds_nothing_copied_from_a_real_skater(self):
        self.assertFalse([p.name for p in PAGE.rglob("*") if p.name.startswith("own")])
        self.assertNotIn("own-s", (PAGE / "learn.json").read_text())


class Plans(unittest.TestCase):
    def test_the_minutes_add_up(self):
        for parts, level, minutes, race, plan in every_plan():
            at = (parts, level, minutes, race)
            self.assertEqual(sum(b["duration_min"] for b in plan["blocks"]), 30 if parts == ["off"] else minutes, at)
            for b in plan["blocks"]:
                self.assertEqual(sum(d["duration_min"] for d in b["drills"]), b["duration_min"], (at, b["name"]))
                self.assertTrue(b["drills"], (at, b["name"]))
                self.assertTrue(all(d["duration_min"] > 0 for d in b["drills"]), at)

    def test_every_skating_drill_says_how_much_and_where_to_look(self):
        for *at, plan in every_plan():
            for b in plan["blocks"]:
                for d in b["drills"]:
                    if "lesson" in d:
                        self.assertTrue(d["sets"] and d["work"] and d["rest"], at)
                        self.assertEqual(len(d["look_for"]), 3)

    def test_starts_and_jumps_stay_safe(self):
        for parts, level, minutes, race, plan in every_plan():
            keys = [d.get("lesson") for b in plan["blocks"] for d in b["drills"]]
            self.assertLessEqual(len([k for k in keys if k in sp.HARD_STARTS]), 1, (parts, level, minutes))
            self.assertLessEqual(sum(d["sets"] for b in plan["blocks"] for d in b["drills"] if d.get("lesson") in sp.HARD_STARTS), 8)
            if race in ("match_today", "match_tomorrow"):
                self.assertFalse(set(keys) & (sp.HARD_STARTS | sp.JUMPS), (parts, level, race))
            if level == "beginner":
                self.assertFalse(set(keys) & sp.NOT_FOR_BEGINNERS)

    def test_no_drill_comes_twice(self):
        for *at, plan in every_plan():
            keys = [d["lesson"] for b in plan["blocks"] for d in b["drills"] if "lesson" in d]
            self.assertEqual(len(keys), len(set(keys)), at)

    def test_sessions_differ(self):
        seen = {tuple(d["name"] for b in sp.build({"parts": ["stride"], "level": "intermediate"}, 60, "no_match", [], random.Random(i))["blocks"] for d in b["drills"]) for i in range(20)}
        self.assertGreater(len(seen), 5)

    def test_wrong_choices_are_refused(self):
        for bad in (None, "x", {}, {"parts": []}, {"parts": ["jumping"], "level": "beginner"}, {"parts": ["stride"], "level": "expert"}, {"parts": "stride", "level": "beginner"}, {"parts": ["off"]}):
            self.assertIsNone(sp.clean(bad))


WEEK = dict(parts=["stride", "corner", "start"], level="intermediate", duration=60, skate_days=[0, 2, 4], off_days=[1, 5], race_day=None)


class Weeks(unittest.TestCase):
    def test_every_week_has_two_half_hours_off_the_skates(self):
        for level in sp.LEVELS:
            for skate, off, race in (([0, 2, 4], [1, 5], None), ([0, 1, 2, 3, 4, 5, 6], [0, 3], 6), ([5], [2, 5], 5), ([6], [0, 6], 0)):
                for seed in range(10):
                    choice = sp.clean_week({**WEEK, "level": level, "skate_days": skate, "off_days": off, "race_day": race})
                    week = sp.build_week(choice, random.Random(seed))
                    self.assertEqual([d["day"] for d in week["days"]], sp.DAYS)
                    offs = [(i, s) for i, d in enumerate(week["days"]) for s in d["sessions"] if s["kind"] == "off"]
                    self.assertEqual([i for i, _ in offs], off)
                    for _, s in offs:
                        self.assertEqual(sum(b["duration_min"] for b in s["blocks"]), 30)
                    self.assertEqual([i for i, d in enumerate(week["days"]) for s in d["sessions"] if s["kind"] == "skate"], skate)
                    hard = [i for i, d in enumerate(week["days"]) if any(x.get("lesson") in sp.HARD_STARTS for s in d["sessions"] for b in s["blocks"] for x in b["drills"])]
                    self.assertLessEqual(len(hard), 2)
                    if race:
                        for i in (race, race - 1):
                            self.assertNotIn(i, hard)

    def test_every_chosen_part_comes_in(self):
        for parts in (["stride"], ["start"], ["corner", "start"], ["stride", "corner", "start"]):
            week = sp.build_week(sp.clean_week({**WEEK, "parts": parts}), random.Random(1))
            seen = {x.get("part") for d in week["days"] for s in d["sessions"] if s["kind"] == "skate" for b in s["blocks"][1:] for x in b["drills"]}
            self.assertTrue(set(parts) <= seen, (parts, seen))

    def test_a_wrong_week_is_refused(self):
        for bad in ({}, {"off_days": [1]}, {"off_days": [1, 1]}, {"off_days": [1, 2, 3]}, {"skate_days": []}, {"skate_days": [9]}, {"duration": 10}, {"race_day": 8}, {"parts": ["off"]}, {"off_days": "x"}):
            self.assertIsNone(sp.clean_week({**WEEK, **bad} if bad else None), bad)


class Swaps(unittest.TestCase):
    def test_another_drill_is_of_the_same_kind_and_time(self):
        for key in sp.DRILLS:
            for level in sp.LEVELS:
                for seed in range(4):
                    new = sp.swap(key, level, 6, ["glide"], random.Random(seed))
                    if new:
                        self.assertEqual((new["part"], new["duration_min"]), (sp.DRILLS[key]["part"], 6))
                        self.assertNotIn(new["lesson"], (key, "glide"))
                        self.assertEqual(new["lesson"] in sp.HARD_STARTS, key in sp.HARD_STARTS)
        self.assertIsNone(sp.swap("nothing", "beginner", 5, []))
        self.assertIsNone(sp.swap("taps", "beginner", "5", []))

    def test_times_can_be_counted_down(self):
        self.assertEqual([sp.seconds(x) for x in ("20 seconds", "2 minutes", "1 minute", "hold 3 seconds", "no rest", "15 metres", "5 seconds each leg")], [20, 120, 60, 3, 0, None, None])


class Route(unittest.TestCase):
    def setUp(self):
        self.saved = []
        app = FastAPI()
        app.include_router(session_planner.router, prefix="/session-planner")
        self.api = TestClient(app)
        squad = {"sport": "Tennis", "age_group": "Senior", "recent_sessions": [], "athletes": [
            {"name": "Asha", "sport": "Skating", "readiness": 90, "acwr_status": "Optimal"},
            {"name": "Bilal", "sport": "Skating", "readiness": 55, "acwr_status": "Optimal"},
            {"name": "Chitra", "sport": "Tennis", "readiness": 20, "acwr_status": "Optimal"}]}
        self.squad = squad
        for name, fake in (("require_active_trial", lambda *_: None), ("check_trial_access", lambda *_: (True, "ok")),
                           ("check_rate_limit", lambda *_: (False, 90)), ("fetch_squad_data", lambda *_: squad),
                           ("save_plan", lambda *a: self.saved.append(a))):
            p = patch.object(session_planner, name, fake)
            p.start()
            self.addCleanup(p.stop)

    def ask(self, **more):
        return self.api.post("/session-planner/generate", json={"academy_id": "a1", "coach_input": {"duration": 60, "match_proximity": "no_match", **more}}).json()

    def test_a_skating_plan_needs_no_ai_and_only_names_skaters(self):
        r = self.ask(speed_skating={"parts": ["stride", "corner"], "level": "beginner"})
        self.assertEqual((r["status"], r["source"]), ("success", "drills"))
        self.assertEqual([(m["athlete_name"], m["flag"]) for m in r["plan"]["modifications"]], [("Asha", "PUSH"), ("Bilal", "MODIFIED")])
        self.assertEqual(len(self.saved), 1)

    def test_a_wrong_choice_gets_a_plain_answer(self):
        self.assertEqual(self.ask(speed_skating={"parts": []})["status"], "error")
        self.assertEqual(self.ask(speed_skating={"parts": ["stride"], "level": "beginner"}, duration=500)["status"], "error")

    def test_a_week_and_a_swap(self):
        r = self.api.post("/session-planner/week", json={"academy_id": "a1", "coach_input": WEEK}).json()
        self.assertEqual((r["status"], len(r["week"]["days"]), len(self.saved)), ("success", 7, 1))
        self.assertEqual(self.api.post("/session-planner/week", json={"academy_id": "a1", "coach_input": {**WEEK, "off_days": [1]}}).json()["status"], "error")
        s = self.api.post("/session-planner/swap", json={"lesson": "taps", "level": "beginner", "minutes": 6, "used": ["glide"]}).json()
        self.assertEqual((s["status"], s["drill"]["part"]), ("success", "stride"))
        self.assertEqual(self.api.post("/session-planner/swap", json={}).json()["status"], "error")

    def test_the_ai_plan_still_waits_its_turn(self):
        self.assertEqual(self.ask(focus="Skill")["status"], "rate_limited")


if __name__ == "__main__":
    unittest.main()
