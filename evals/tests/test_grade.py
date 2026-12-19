"""Tests for grade.py: known-good and known-bad outputs must score as expected.

The golden outputs come from real eval runs (December 2026) plus two hand-made ones for eval 4.
Run: python3 -m unittest discover -s evals/tests
"""
import json
import os
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
EVALS = os.path.dirname(HERE)
sys.path.insert(0, EVALS)
import grade  # noqa: E402

with open(os.path.join(EVALS, "evals.json")) as f:
    SPEC = {e["id"]: e for e in json.load(f)["evals"]}


def run(eval_id, golden, reply=""):
    ev = SPEC[eval_id]
    fixture = os.path.join(EVALS, ev["fixture"]) if ev.get("fixture") else None
    res = grade.grade(os.path.join(HERE, "golden", golden), ev["checks"], fixture, reply, no_validate=True)
    return {e["id"]: e["passed"] for e in res["expectations"]}


class GradeTest(unittest.TestCase):
    def test_every_check_in_evals_json_exists(self):
        for ev in SPEC.values():
            for c in ev["checks"]:
                self.assertIn(c["id"], grade.CHECKS, f"eval {ev['id']}")

    def test_fixtures_fail_the_task(self):
        # An untouched fixture must not pass: otherwise the eval measures nothing.
        for eid, ev in SPEC.items():
            if ev.get("fixture"):
                res = grade.grade(os.path.join(EVALS, ev["fixture"]), ev["checks"], os.path.join(EVALS, ev["fixture"]), "", no_validate=True)
                self.assertLess(res["summary"]["pass_rate"], 1.0, f"eval {eid}: the fixture alone passes")

    def test_eval2_good_passes_everything(self):
        res = run(2, "eval2-good")
        self.assertTrue(all(res.values()), res)

    def test_eval2_bad_fails_what_was_wrong(self):
        res = run(2, "eval2-bad")
        for c in ("preserves_layout", "versions_symlinked", "env_layout", "same_modules", "rbac"):
            self.assertFalse(res[c], c)
        for c in ("env_files", "env_no_resources", "provider_rule"):
            self.assertTrue(res[c], c)

    def test_eval3_bad_fails_what_was_wrong(self):
        res = run(3, "eval3-bad")
        for c in ("shared_versions_pinned", "versions_symlinked", "env_layout", "env_no_resources", "module_files", "rbac"):
            self.assertFalse(res[c], c)
        self.assertTrue(res["provider_rule"])

    def test_eval4_good_passes(self):
        res = run(4, "eval4-good")
        self.assertTrue(all(res.values()), res)

    def test_eval4_restructured_fails(self):
        res = run(4, "eval4-bad")
        self.assertFalse(res["preserves_layout"])
        self.assertFalse(res["new_module"])

    def test_reply_mentions(self):
        ok = grade.CHECKS["reply_mentions"](None, {"reply": "Apply order: bootstrap, then platform"}, pattern="apply order")
        self.assertTrue(ok[1])
        ok = grade.CHECKS["reply_mentions"](None, {"reply": "done"}, pattern="apply order")
        self.assertFalse(ok[1])


if __name__ == "__main__":
    unittest.main()
