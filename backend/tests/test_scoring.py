"""The two scores have to make sense together. No database connection is made."""
import random
import sys
import types
import unittest
from datetime import datetime, timedelta, timezone
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

fake_db = types.ModuleType("db")
fake_db.safe_query = None
fake_db.get_client = lambda: None
with patch.dict(sys.modules, {"db": fake_db}):
    sys.modules.pop("routes.ai", None)
    from routes import ai
    sys.modules.pop("routes.ai", None)

from alert_thresholds import ready_level, very_sore_run, worst_level

NOW = datetime(2026, 12, 24, 6, 0, tzinfo=timezone.utc)


def check(day, energy, sleep, soreness, mood):
    return dict(created_at=(NOW - timedelta(days=day, hours=1)).isoformat(),
                energy=energy, sleep=sleep, soreness=soreness, mood=mood)


def session(day, rpe=5, duration=60, intensity="Medium", notes=""):
    return dict(created_at=(NOW - timedelta(days=day, hours=14)).isoformat(),
                rpe=rpe, duration=duration, intensity=intensity, coach_notes=notes)


def score(checks=(), sessions=()):
    metrics = ai.calculate_readiness(list(sessions), list(checks), [], NOW)
    return metrics, ai.score_injury_risk(list(sessions), list(checks), [], metrics, NOW)


class ScoringTest(unittest.TestCase):
    def test_one_better_morning_does_not_turn_a_sore_athlete_green(self):
        bad = [check(d, 3, 4, 9, 4) for d in range(1, 16)]
        hard = [session(d, 8, 90, "High", "Sore, looked tired") for d in range(15)]
        for today in ((3, 4, 9, 4), (7, 6, 8, 4), (8, 8, 7, 8)):
            with self.subTest(today=today):
                m, k = score([check(0, *today), *bad], hard)
                self.assertEqual(ready_level(m["readiness"]), "yellow")
                self.assertEqual((k["risk_level"], m["level"]), ("red", "red"))

    def test_a_bad_check_in_shows_without_any_sessions(self):
        usual = [check(d, 7, 7, 3, 7) for d in range(1, 20)]
        good, _ = score([check(0, 7, 7, 3, 7), *usual])
        sore, risk = score([check(0, 4, 4, 9, 7), *usual])
        self.assertEqual(ready_level(good["readiness"]), "green")
        self.assertLess(sore["readiness"], good["readiness"] - 12)
        self.assertGreaterEqual(risk["injury_risk_score"], 30)

    def test_a_steady_healthy_athlete_is_green_with_a_low_risk_that_is_not_zero(self):
        m, k = score([check(d, 8, 8, 2, 8) for d in range(20)], [session(d) for d in range(1, 28, 2)])
        self.assertEqual((ready_level(m["readiness"]), k["risk_level"], m["level"]), ("green",) * 3)
        self.assertGreater(k["injury_risk_score"], 0)
        self.assertLess(k["injury_risk_score"], 25)

    def test_old_rows_say_nothing_about_today(self):
        for rows in (dict(), dict(checks=[check(119, 2, 2, 9, 3)]), dict(sessions=[session(119, 9)]),
                     dict(checks=[check(40, 9, 9, 1, 9)], sessions=[session(90)])):
            with self.subTest(rows=rows):
                m, k = score(**rows)
                self.assertEqual((m["readiness"], m["risk_tier"], m["level"]), (None, "No Data", "unknown"))
                self.assertEqual((k["injury_risk_score"], k["risk_level"]), (None, "unknown"))
        # A hard session in the summer does not contradict this morning.
        fresh = [check(d, 8, 8, 2, 8) for d in range(5)]
        self.assertEqual(score(fresh, [session(119, 9, intensity="High", notes="Knee pain")]), score(fresh))

    def test_the_scores_never_contradict_each_other(self):
        rnd = random.Random(24)
        for _ in range(2000):
            lean = rnd.randint(0, 6)
            n = lambda: min(10, max(1, lean + rnd.randint(0, 5)))
            checks = [check(d, n(), n(), 11 - n(), n()) for d in range(35) if rnd.random() < .6]
            sessions = [session(d, rnd.randint(3, 10), rnd.choice((45, 90, 150)), rnd.choice(("Low", "Medium", "High")),
                                rnd.choice(("", "", "Sore knee", "Very good"))) for d in range(35) if rnd.random() < rnd.random()]
            m, k = score(checks, sessions)
            if m["readiness"] is None:
                self.assertIsNone(k["injury_risk_score"])
                continue
            self.assertTrue(5 <= m["readiness"] <= 98 and 0 < k["injury_risk_score"] <= 98)
            colour = ready_level(m["readiness"])
            if k["risk_level"] == "red" or m["acwr"] > 1.5 or very_sore_run(checks, NOW):
                self.assertNotEqual(colour, "green")
            self.assertEqual(m["level"], worst_level(colour, k["risk_level"]))

    def test_more_soreness_never_looks_better(self):
        usual = [check(d, 6, 6, 5, 6) for d in range(1, 20)]
        got = [score([check(0, 6, 6, s, 6), *usual], [session(3), session(9), session(15)]) for s in range(1, 11)]
        ready = [m["readiness"] for m, _ in got]
        risk = [k["injury_risk_score"] for _, k in got]
        self.assertEqual(ready, sorted(ready, reverse=True))
        self.assertEqual(risk, sorted(risk))


if __name__ == "__main__":
    unittest.main()
