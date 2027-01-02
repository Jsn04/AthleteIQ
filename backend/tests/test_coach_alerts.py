"""Isolated tests. No database or Firebase connection is made."""
import sys
import types
import unittest
from pathlib import Path
from unittest.mock import patch, Mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
# The scoring module imports service clients at module load. Replace them here.
stubs = {}
for name in ("db", "llm", "ml_model", "ses_utils", "trial", "push_delivery"):
    module = types.ModuleType(name)
    stubs[name] = module
stubs["db"].safe_query = Mock(side_effect=AssertionError("Unexpected database call"))
stubs["db"].get_client = Mock()
stubs["llm"].call_llm = Mock()
stubs["llm"].RATE_LIMIT_MSG = "rate limited"
stubs["trial"].check_trial_access = Mock(return_value=True)
stubs["trial"].require_active_trial = Mock()
stubs["push_delivery"].send_to_tokens = Mock()
stubs["push_delivery"]._firebase = Mock()
services = patch.dict(sys.modules, stubs)
services.start()
unittest.addModuleCleanup(services.stop)
from routes.ai import score_injury_risk, profile_visual_history, calculate_readiness
from routes import messages, wellness
import coach_alerts as alerts

from datetime import datetime, timedelta, timezone

from alert_thresholds import injury_level, very_sore_run


class AlertsTest(unittest.TestCase):
    def test_thresholds(self):
        self.assertEqual(alerts.alert_reasons({"readiness": 59}, {}), ["readiness"])
        self.assertEqual(alerts.alert_reasons({"readiness": 60}, {"injury_risk_score": 39}), [])
        self.assertEqual(injury_level(39), "green")
        self.assertEqual(injury_level(40), "yellow")
        self.assertEqual(injury_level(70), "red")
        self.assertEqual(alerts.alert_reasons({"readiness": 59}, {"injury_risk_score": 40}),
                         ["readiness", "risk_yellow"])
        self.assertEqual(alerts.alert_reasons({"readiness": 60}, {"injury_risk_score": 70}), ["risk_red"])
        self.assertEqual(alerts.alert_reasons({"risk_tier": "No Data", "readiness": 20}, {}), [])
        self.assertEqual(alerts.alert_reasons({"readiness": None}, {"injury_risk_score": 70}), [])
        self.assertIsNone(score_injury_risk([], [], [])["injury_risk_score"])

    def test_scoring_and_history(self):
        checks = [{"created_at": "2026-12-23T10:00:00+00:00",
                   "energy": 3, "sleep": 3, "soreness": 8, "mood": 4}]
        metrics = calculate_readiness([], checks)
        risk = score_injury_risk([], checks, [], metrics)
        self.assertEqual(risk["risk_level"], injury_level(risk["injury_risk_score"]))
        self.assertIn("load_bands", metrics)
        trend, usual = profile_visual_history(checks, [], [])
        self.assertEqual(usual, {})

    def test_always_sore_is_raised_without_sessions(self):
        now = datetime.now(timezone.utc)
        def days(*soreness, step=24):
            return [{"created_at": (now - timedelta(hours=step * i)).isoformat(),
                     "energy": 3, "sleep": 3, "soreness": s, "mood": 3} for i, s in enumerate(soreness)]
        self.assertTrue(very_sore_run(days(9, 7, 8)))
        self.assertFalse(very_sore_run(days(9, 6, 9)))
        self.assertFalse(very_sore_run(days(9, 9)))
        self.assertFalse(very_sore_run(days(9, 9, 9, step=100)))
        self.assertFalse(very_sore_run([{"soreness": 9}, {"created_at": "x", "soreness": 9}]))
        # Three answers on one day are one day.
        self.assertFalse(very_sore_run(days(9, 9, 9, step=0)))
        checks = days(*[9] * 14)
        metrics = calculate_readiness([], checks)
        risk = score_injury_risk([], checks, [], metrics)
        self.assertGreaterEqual(risk["injury_risk_score"], 40)
        self.assertNotEqual(risk["risk_level"], "green")
        self.assertIn("risk_yellow", alerts.alert_reasons(metrics, risk))
        calm = days(*[3] * 14)
        self.assertEqual(alerts.alert_reasons({"readiness": 80}, score_injury_risk([], [
            {**c, "sleep": 8, "energy": 8, "mood": 8} for c in calm], [])), [])

    def test_whose_phone_an_alert_goes_to(self):
        devices = [
            {"token": "all", "role": "coach", "coach_sport": "", "academy_id": "a"},
            {"token": "run", "role": "coach", "coach_sport": " Running ", "academy_id": "a"},
            {"token": "tennis", "role": "coach", "coach_sport": "Tennis", "academy_id": "a"},
            {"token": "athlete", "role": "athlete", "athlete_name": "Riya", "academy_id": "a"},
            {"token": "old", "athlete_name": "Sam", "academy_id": "a"},
        ]
        self.assertEqual(alerts.matching_tokens(devices, "running"), ["all", "run"])
        self.assertEqual(alerts.matching_tokens(devices, None), ["all"])
        self.assertEqual(alerts.athlete_tokens(devices, "  riya "), ["athlete"])
        # A phone from before roles still belongs to its athlete.
        self.assertEqual(alerts.athlete_tokens(devices, "Sam"), ["old"])
        # A coach who shares the name isn't told, and neither is anybody without one.
        self.assertEqual(alerts.athlete_tokens([{"token": "c", "role": "coach", "athlete_name": "Riya"}], "Riya"), [])
        self.assertEqual(alerts.athlete_tokens([{"token": "x", "role": "athlete", "athlete_name": ""}], ""), [])

    def test_daily_claim_and_escalation(self):
        seen = set()
        def claim(academy, name, reason, day):
            key = (academy, name, reason, day)
            if key in seen:
                return False
            seen.add(key)
            return True
        with patch.object(alerts, "_claim", side_effect=claim):
            self.assertTrue(alerts._claim("a", "Riya", "risk_yellow", "2026-12-23"))
            self.assertFalse(alerts._claim("a", "Riya", "risk_yellow", "2026-12-23"))
            self.assertTrue(alerts._claim("a", "Riya", "risk_red", "2026-12-23"))
            self.assertTrue(alerts._claim("a", "Riya", "risk_yellow", "2026-12-24"))

    def test_combined_alert_and_delivery_failure(self):
        db = Mock()
        query = db.table.return_value.select.return_value.eq.return_value.eq.return_value
        for q in (query, query.is_.return_value):
            q.order.return_value.limit.return_value.execute.return_value = Mock(data=[{"energy": 3}])
        def read(fn):
            return fn(db)
        with patch.object(alerts, "safe_query", side_effect=read), \
             patch.object(alerts, "_targets", return_value=["phone"]), \
             patch.object(alerts, "_claim", return_value=True), \
             patch("routes.ai.calculate_readiness", return_value={"readiness": 48}), \
             patch("routes.ai.score_injury_risk", return_value={"injury_risk_score": 70}), \
             patch.object(alerts, "send_to_tokens", return_value=1) as send:
            alerts.check_coach_alerts("a", "Riya")
            send.assert_called_once_with(["phone"], "Riya needs a look",
                "Ready to train: 48/100 today. Injury risk is high.",
                {"type": "risk", "athlete_name": "Riya"}, "athlete_alerts")
            send.side_effect = RuntimeError("offline")
            with patch.object(alerts, "_release") as release, patch.object(alerts.log, "warning"):
                alerts.check_coach_alerts("a", "Riya")
                release.assert_called_once()

    def test_a_message_tells_the_other_side(self):
        for sender, told in (("coach", alerts.message_athlete), ("athlete", alerts.message_coach)):
            tasks = Mock()
            with patch.object(messages, "safe_query", return_value=Mock(data=[{"id": 1}])):
                messages.send_message({"athlete_name": "Riya", "sender": sender, "text": "Hi"}, tasks, "a")
            tasks.add_task.assert_called_once_with(told, "a", "Riya")
        tasks = Mock()
        with patch.object(messages, "safe_query", return_value=Mock(data=[])):
            messages.send_message({"athlete_name": "Riya", "sender": "coach", "text": "Hi"}, tasks, "a")
        tasks.add_task.assert_not_called()

    def test_an_athlete_is_told_without_the_words(self):
        answers = [Mock(data=[{"token": "t", "role": "athlete", "athlete_name": "Riya"}]), Mock(data=[{"academy_type": "gym"}])]
        with patch.object(alerts, "safe_query", side_effect=answers), patch.object(alerts, "send_to_tokens") as send:
            alerts.message_athlete("a", "Riya")
        send.assert_called_once_with(["t"], "Message from your trainer", "Open the conversation to read it.",
                                     {"type": "message", "athlete_name": "Riya"}, "coach_messages")
        with patch.object(alerts, "safe_query", side_effect=RuntimeError("down")), patch.object(alerts.log, "warning") as warned:
            alerts.message_athlete("a", "Riya")
            warned.assert_called_once()

    def test_checkin_schedules_background_and_push_failure_isolated(self):
        tasks = Mock()
        with patch.object(wellness, "safe_query", return_value=Mock(data=[{"id": 1}])), \
             patch.object(wellness, "invalidate_ai_cache"):
            from tests.signed_in import asking
            result = wellness.submit_checkin(asking(), {"athlete_name": "Riya"}, tasks, "a")
        self.assertEqual(result, [{"id": 1}])
        tasks.add_task.assert_called_with(alerts.check_coach_alerts, "a", "Riya")
        with patch.object(alerts, "_targets", side_effect=RuntimeError("offline")), \
             patch.object(alerts.log, "warning"):
            alerts.message_coach("a", "Riya")


if __name__ == "__main__":
    unittest.main()
