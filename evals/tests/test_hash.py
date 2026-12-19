"""The hash run_evals.py records must equal the one check_pr.py computes for the same files."""
import os
import sys
import tempfile
import unittest

EVALS = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, EVALS)
import run_evals as r  # noqa: E402


class HashTest(unittest.TestCase):
    def test_materialized_copy_hashes_like_the_checkout(self):
        with tempfile.TemporaryDirectory() as tmp:
            copy = r.materialize(r.SKILL_ROOT, os.path.join(tmp, "new"))
            self.assertEqual(r.content_hash(copy, r.SKILL_PATHS), r.content_hash(r.SKILL_ROOT, r.SKILL_PATHS))

    def test_hash_changes_with_content(self):
        with tempfile.TemporaryDirectory() as tmp:
            copy = r.materialize(r.SKILL_ROOT, os.path.join(tmp, "new"))
            before = r.content_hash(copy, r.SKILL_PATHS)
            with open(os.path.join(copy, "SKILL.md"), "a") as f:
                f.write("\n")
            self.assertNotEqual(before, r.content_hash(copy, r.SKILL_PATHS))


if __name__ == "__main__":
    unittest.main()
