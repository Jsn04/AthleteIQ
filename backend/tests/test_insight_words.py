"""The labelled answer behind an athlete's advice. No services are called."""
import sys
import types
import unittest
from pathlib import Path
from unittest.mock import Mock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
stubs = {n: types.ModuleType(n) for n in ("db", "llm", "ml_model", "ses_utils", "trial")}
stubs["db"].safe_query = Mock(side_effect=AssertionError("Unexpected database call"))
stubs["db"].get_client = Mock()
stubs["llm"].call_llm = Mock()
stubs["llm"].RATE_LIMIT_MSG = "rate limited"
stubs["trial"].check_trial_access = Mock(return_value=True)
with patch.dict(sys.modules, stubs):
    sys.modules.pop("routes.ai", None)
    from routes.ai import _plan_words, _read_insight
    sys.modules.pop("routes.ai", None)


class ReadInsightTest(unittest.TestCase):
    def test_every_line(self):
        got = _read_insight(
            "INSIGHT: Sleep was 4/10.\nCOACH_ADVICE: Keep it short.\n"
            "**ATHLETE_MESSAGE:** You slept 4/10.\nATHLETE_ADVICE: Go to bed early.\n"
            "RISK: Yellow\nSCORE: 99", 61)
        self.assertEqual(got, {
            "insight": "Sleep was 4/10.", "coach_advice": "Keep it short.",
            "athlete_message": "You slept 4/10.", "athlete_advice": "Go to bed early.",
            "risk": "yellow", "score": 61})

    def test_nothing_useful(self):
        self.assertEqual(_read_insight("rate limited", 61), {})
        self.assertEqual(_read_insight("", 61), {})
        self.assertEqual(_read_insight("RISK: maybe", 61), {})


class PlanTest(unittest.TestCase):
    def test_steps_match_the_app(self):
        fine = {"soreness": 2, "sleep": 8, "energy": 8, "mood": 8}
        self.assertIn("rest", _plan_words(44, fine))
        self.assertIn("easier", _plan_words(45, fine))
        self.assertIn("easier", _plan_words(59, fine))
        self.assertEqual(_plan_words(60, fine), "train as planned")

    def test_a_poor_answer_changes_a_good_day(self):
        self.assertIn("soreness", _plan_words(80, {"soreness": 8}))
        self.assertIn("tired", _plan_words(80, {"sleep": 3}))
        self.assertIn("quiet word", _plan_words(80, {"mood": 2}))
        self.assertEqual(_plan_words(80, {"sleep": None}), "train as planned")


if __name__ == "__main__":
    unittest.main()
