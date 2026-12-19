#!/usr/bin/env python3
"""CI gate for pull requests: a PR that changes the skill or the eval suite must carry eval results
for exactly its own version, compared with the version on the base branch, and must not score worse.

  python3 evals/check_pr.py --base origin/main

The results are made locally with
  python3 evals/run_evals.py --baseline origin/main --save
and committed in evals/results/latest/. This script calls no model: it only checks those results.
"""
import argparse
import json
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import run_evals as r  # noqa: E402

WATCHED = ("SKILL.md", "references/", "evals/evals.json", "evals/grade.py", "evals/fixtures/")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--base", default="origin/main", help="the PR's base branch, as a git ref")
    ap.add_argument("--tolerance", type=float, default=0.0, help="allowed drop in overall pass rate")
    a = ap.parse_args()

    base_commit = r.git_commit(a.base)
    if not base_commit:
        sys.exit(f"cannot resolve {a.base}: fetch it first (actions/checkout with fetch-depth: 0)")
    changed = subprocess.run(["git", "diff", "--name-only", f"{a.base}...HEAD"], cwd=r.SKILL_ROOT,
                             capture_output=True, text=True, check=True).stdout.split()
    touched = [f for f in changed if f.startswith(WATCHED)]
    if not touched:
        print(f"No change to the skill or the eval suite ({', '.join(WATCHED)}): no eval results needed.")
        return

    areas = sorted({f if not f.startswith("evals/fixtures/") else "evals/fixtures/" for f in touched})
    print(f"Changed: {', '.join(areas)}: this PR needs eval results in evals/results/latest/.")
    path = os.path.join(r.RESULTS, "benchmark.json")
    errors = []
    if not os.path.exists(path):
        fail([f"{os.path.relpath(path, r.SKILL_ROOT)} is missing. Run: python3 evals/run_evals.py --baseline {a.base} --save"])
    bench = json.load(open(path))
    m = bench["metadata"]

    # 1. The results are for exactly this PR's skill and eval suite.
    new_hash = r.content_hash(r.SKILL_ROOT, r.SKILL_PATHS)
    if m.get("new_skill_hash") != new_hash:
        errors.append(f"results are for another version of the skill (hash {m.get('new_skill_hash')}, this PR {new_hash}): "
                      "the skill changed after the evals ran. Run them again.")
    suite_hash = r.content_hash(r.SKILL_ROOT, r.SUITE_PATHS)
    if m.get("suite_hash") != suite_hash:
        errors.append(f"results were made with another eval suite (hash {m.get('suite_hash')}, this PR {suite_hash}). Run them again.")

    # 2. Compared with the skill as it is on the base branch now.
    with tempfile.TemporaryDirectory() as tmp:
        base_dir = r.materialize(a.base, os.path.join(tmp, "base"))
        base_hash = r.content_hash(base_dir, r.SKILL_PATHS)
    if m.get("base_skill_hash") != base_hash:
        errors.append(f"results compare with another base version (hash {m.get('base_skill_hash')}, {a.base} is {base_hash}): "
                      f"update the branch and run the evals again with --baseline {a.base}.")

    # 3. Complete: every eval, both configs, no errored runs.
    with open(os.path.join(HERE, "evals.json")) as f:
        names = [e["name"] for e in json.load(f)["evals"]]
    missing = [n for n in names if n not in bench.get("evals", {})]
    if missing:
        errors.append(f"evals missing from the results: {missing}")
    if set(bench.get("configs", {})) != {"new", "base"}:
        errors.append(f"results need configs new and base, got {sorted(bench.get('configs', {}))}")
    errored = [f"{n}/{c}" for n, per in bench.get("evals", {}).items() for c, v in per.items() if v.get("errored_runs")]
    if errored:
        errors.append(f"runs that ended in an error: {errored}")

    # 4. No regression.
    if not errors:
        new = bench["configs"]["new"]["pass_rate"]["mean"]
        base = bench["configs"]["base"]["pass_rate"]["mean"]
        if new < base - a.tolerance:
            errors.append(f"pass rate regressed: new {new:.3f} < base {base:.3f}")
        for n, per in bench["evals"].items():
            dn, db = per["new"]["pass_rate"]["mean"], per["base"]["pass_rate"]["mean"]
            if dn < db:
                print(f"warning: {n} scores lower than base ({dn:.2f} < {db:.2f}); failed checks: {per['new']['failed_checks']}")

    print()
    print(open(os.path.join(r.RESULTS, "benchmark.md")).read() if os.path.exists(os.path.join(r.RESULTS, "benchmark.md")) else "")
    if errors:
        fail(errors)
    print("Eval results are present, current and do not regress.")


def fail(errors):
    print("\nEVAL CHECK FAILED", flush=True)
    for e in errors:
        print(f"- {e}", flush=True)
    sys.exit(1)


if __name__ == "__main__":
    main()
