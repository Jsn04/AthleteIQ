"""Which model answers when one has used up its allowance. Nothing is sent."""
import sys
import types
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.modules.pop("llm", None)
import llm

DAY = "Error code: 429 - rate_limit_exceeded: requests per day (RPD). Please try again in 14m24s. Need more"


class ModelsTest(unittest.TestCase):
    def setUp(self):
        llm._resting.clear()
        self.asked, self.used_up, self.now = [], set(), 1000.0

        def create(model, **_):
            self.asked.append(model)
            if model in self.used_up:
                raise RuntimeError(DAY)
            return types.SimpleNamespace(choices=[types.SimpleNamespace(message=types.SimpleNamespace(content=model))])

        client = types.SimpleNamespace(chat=types.SimpleNamespace(completions=types.SimpleNamespace(create=create)))
        for name, value in (("_get_groq", lambda: client), ("AI_PROVIDER", "groq"),
                            ("time", types.SimpleNamespace(monotonic=lambda: self.now))):
            change = patch.object(llm, name, value)
            change.start()
            self.addCleanup(change.stop)

    def test_the_other_model_takes_over_and_hands_back(self):
        self.assertEqual(llm._call_llm_sync("hi"), llm.AI_MODEL)
        self.used_up = {llm.AI_MODEL}
        self.asked.clear()
        for _ in range(3):
            self.assertEqual(llm._call_llm_sync("hi"), llm.ASSISTANT_MODEL)
        self.assertEqual(self.asked.count(llm.AI_MODEL), 1)  # not asked again while it rests
        self.used_up = set()
        self.now += 865
        self.assertEqual(llm._call_llm_sync("hi"), llm.AI_MODEL)

    def test_both_used_up_says_so_without_asking_again(self):
        self.used_up = {llm.AI_MODEL, llm.ASSISTANT_MODEL}
        for _ in range(4):
            self.assertEqual(llm._call_llm_sync("hi"), llm.RATE_LIMIT_MSG)
        self.assertEqual(len(self.asked), 2)

    def test_how_long_to_wait(self):
        for text, seconds in (("in 14m24s.", 864), ("in 997ms.", 1), ("in 7.5s.", 7.5), ("in 1h2m3s.", 900), ("later", 1)):
            with self.subTest(text=text):
                llm._rest("m", "Please try again " + text)
                self.assertAlmostEqual(llm._resting["m"] - self.now, seconds)


if __name__ == "__main__":
    unittest.main()
