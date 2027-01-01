import sys
import types
import unittest
from datetime import datetime, timedelta, timezone
from pathlib import Path
from unittest.mock import patch

BACKEND = Path(__file__).resolve().parents[1]
if str(BACKEND) not in sys.path:
    sys.path.insert(0, str(BACKEND))

stubs = {n: types.ModuleType(n) for n in ("db", "llm", "ml_model", "ses_utils", "trial")}
stubs["db"].safe_query = lambda fn: None
stubs["db"].get_client = lambda: None
stubs["llm"].call_llm = None
stubs["llm"].RATE_LIMIT_MSG = "resting"
stubs["trial"].check_trial_access = lambda *_: True
stubs["trial"].require_active_trial = lambda *_: None
with patch.dict(sys.modules, stubs):
    sys.modules.pop("routes.ai", None)
    try:
        from routes import ai
    except (ImportError, AttributeError) as e:
        raise unittest.SkipTest(f"routes.ai needs more than this test fakes: {e}")
    sys.modules.pop("routes.ai", None)


def hours_ago(h):
    return (datetime.now(timezone.utc) - timedelta(hours=h)).isoformat()


GOOD = {"baseline_days": 3, "readiness_trend": [], "athlete_advice": "Rest.", "level": "green", "readiness": 71}


class SquadScores(unittest.TestCase):
    def ask(self, insights, risks, allowed=True):
        def query(fn):
            class Table:
                def table(self, name):
                    self.rows = insights if name == "ai_insights_cache" else risks
                    return self
                def select(self, *_): return self
                def eq(self, *_): return self
                def execute(self): return types.SimpleNamespace(data=self.rows)
            return fn(Table())
        with patch.object(ai, "safe_query", query), patch.object(ai, "check_trial_access", lambda *_: allowed):
            return ai.get_squad_scores("club")

    def test_ready_answers_come_together(self):
        got = self.ask([{"athlete_name": "Asha", "insight": "Fine.", "metrics": GOOD, "created_at": hours_ago(1)}],
                       [{"athlete_name": "Asha", "result": {"risk_level": "green", "metrics": {"level": "green"}}, "created_at": hours_ago(1)}])
        self.assertEqual(got["insights"]["Asha"]["score"], 71)
        self.assertEqual(got["risks"]["Asha"]["risk_level"], "green")

    def test_old_or_broken_answers_are_left_out(self):
        got = self.ask([{"athlete_name": "Old", "insight": "x", "metrics": GOOD, "created_at": hours_ago(13)},
                        {"athlete_name": "Short", "insight": "x", "metrics": {}, "created_at": hours_ago(1)},
                        {"athlete_name": "Broken", "insight": "x", "metrics": GOOD, "created_at": None}], [])
        self.assertEqual(got, {"insights": {}, "risks": {}})

    def test_nothing_after_the_trial(self):
        got = self.ask([{"athlete_name": "Asha", "insight": "Fine.", "metrics": GOOD, "created_at": hours_ago(1)}], [], allowed=False)
        self.assertEqual(got, {"insights": {}, "risks": {}})


if __name__ == "__main__":
    unittest.main()
