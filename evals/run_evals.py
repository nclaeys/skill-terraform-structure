#!/usr/bin/env python3
"""Run the terraform-structure evals: each eval prompt through `claude -p`, once per skill version,
then grade the outputs and compare the versions.

Configs:
  new   the skill in this checkout (SKILL.md + references/)
  base  --baseline: `none` (no skill), a git ref (`origin/main`, the version before a PR), or a path

Each run gets a fresh directory with the eval's fixture, and the skill installed as a project
skill in .claude/skills/. Claude runs with `--setting-sources project`, so your personal skills,
settings and hooks are not loaded: the runs without the skill are a clean baseline, and the runs
with it must trigger it from its description, as in real use.

  python3 evals/run_evals.py --baseline none                   # does the skill help at all?
  python3 evals/run_evals.py --baseline origin/main --gate 0   # is this change at least as good?
  python3 evals/run_evals.py --evals 4 --runs 3 --baseline none

Writes <out>/<eval>/<config>/run-<n>/{outputs/,reply.txt,transcript.jsonl,timing.json,grading.json}
and <out>/benchmark.{json,md}. Needs `claude` (logged in, or ANTHROPIC_API_KEY) and `terraform`.
"""
import argparse
import concurrent.futures as cf
import datetime as dt
import json
import os
import shutil
import statistics
import subprocess
import sys
import io
import tarfile
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
SKILL_ROOT = os.path.dirname(HERE)
SKILL_NAME = "terraform-structure"
SKILL_PATHS = ("SKILL.md", "references")
sys.path.insert(0, HERE)
import grade  # noqa: E402


def log(*a):
    print(dt.datetime.now().strftime("%H:%M:%S"), *a, file=sys.stderr, flush=True)


# --------------------------------------------------------------------------- skill versions

SUITE_PATHS = ("evals/evals.json", "evals/grade.py", "evals/fixtures")
RESULTS = os.path.join(HERE, "results", "latest")


def content_hash(root, paths):
    """sha256 over the files under root/paths (sorted, path + bytes): which version was evaluated."""
    import hashlib
    h = hashlib.sha256()
    files = []
    for p in paths:
        full = os.path.join(root, p)
        if os.path.isfile(full) or os.path.islink(full):
            files.append(p)
        for d, ds, fs in os.walk(full):
            ds[:] = sorted(x for x in ds if x not in ("__pycache__", ".terraform"))
            files += [os.path.relpath(os.path.join(d, f), root) for f in fs if not f.endswith(".pyc")]
    for f in sorted(set(files)):
        full = os.path.join(root, f)
        h.update(f.encode() + b"\0")
        h.update((("link:" + os.readlink(full)).encode() if os.path.islink(full) else open(full, "rb").read()) + b"\0")
    return h.hexdigest()[:16]


def git_commit(ref):
    p = subprocess.run(["git", "rev-parse", ref], cwd=SKILL_ROOT, capture_output=True, text=True)
    return p.stdout.strip() if p.returncode == 0 else None


def materialize(spec, dest):
    """Write the skill version `spec` (path, git ref or 'none') to dest. Returns dest or None."""
    if spec == "none":
        return None
    os.makedirs(dest, exist_ok=True)
    if os.path.isdir(spec):
        for p in SKILL_PATHS:
            src = os.path.join(spec, p)
            if os.path.isdir(src):
                shutil.copytree(src, os.path.join(dest, p))
            elif os.path.exists(src):
                shutil.copy2(src, os.path.join(dest, p))
        return dest
    paths = [p for p in SKILL_PATHS
             if subprocess.run(["git", "cat-file", "-e", f"{spec}:{p}"], cwd=SKILL_ROOT, capture_output=True).returncode == 0]
    if "SKILL.md" not in paths:
        sys.exit(f"{spec}: no SKILL.md at that git ref")
    tar = subprocess.run(["git", "archive", spec, *paths], cwd=SKILL_ROOT, capture_output=True, check=True).stdout
    tarfile.open(fileobj=io.BytesIO(tar)).extractall(dest)
    return dest


# --------------------------------------------------------------------------- one run


def run_one(ev, suffix, config, skill_dir, run_dir, model, timeout, no_validate):
    work = tempfile.mkdtemp(prefix=f"tfs-{ev['name']}-{config}-")
    cache = tempfile.mkdtemp(prefix="tfs-plugins-")
    try:
        fixture = os.path.join(HERE, ev["fixture"]) if ev.get("fixture") else None
        if fixture:
            shutil.copytree(fixture, work, symlinks=True, dirs_exist_ok=True)
        if skill_dir:
            shutil.copytree(skill_dir, os.path.join(work, ".claude", "skills", SKILL_NAME))
        cmd = ["claude", "-p", f"{ev['prompt']}\n\n{suffix}", "--setting-sources", "project",
               "--permission-mode", "bypassPermissions", "--output-format", "stream-json", "--verbose"]
        if model:
            cmd += ["--model", model]
        env = dict(os.environ, TF_PLUGIN_CACHE_DIR=cache, TF_IN_AUTOMATION="1")
        t0 = dt.datetime.now()
        try:
            p = subprocess.run(cmd, cwd=work, env=env, capture_output=True, text=True, timeout=timeout)
            stdout, err = p.stdout, p.stderr[-2000:]
        except subprocess.TimeoutExpired as e:
            stdout, err = (e.stdout or b"").decode() if isinstance(e.stdout, bytes) else (e.stdout or ""), "timeout"
        wall = (dt.datetime.now() - t0).total_seconds()

        os.makedirs(run_dir, exist_ok=True)
        with open(os.path.join(run_dir, "transcript.jsonl"), "w") as f:
            f.write(stdout)
        events = []
        for line in stdout.splitlines():
            try:
                events.append(json.loads(line))
            except ValueError:
                pass
        result = next((e for e in reversed(events) if e.get("type") == "result"), {})
        triggered = skill_triggered(events)
        reply = result.get("result") or ""
        with open(os.path.join(run_dir, "reply.txt"), "w") as f:
            f.write(reply)
        usage = result.get("usage") or {}
        tokens = sum(usage.get(k, 0) or 0 for k in ("input_tokens", "output_tokens", "cache_creation_input_tokens", "cache_read_input_tokens"))
        timing = {"total_tokens": tokens, "output_tokens": usage.get("output_tokens", 0),
                  "total_cost_usd": result.get("total_cost_usd"), "duration_ms": result.get("duration_ms"),
                  "total_duration_seconds": round(wall, 1), "num_turns": result.get("num_turns"),
                  "is_error": result.get("is_error", True), "error": None if result else err}
        with open(os.path.join(run_dir, "timing.json"), "w") as f:
            json.dump(timing, f, indent=2)

        out = os.path.join(run_dir, "outputs")
        shutil.copytree(work, out, symlinks=True,
                        ignore=shutil.ignore_patterns(".terraform", ".claude", "*.tfstate*", "tfplan*"))
        g = grade.grade(out, ev["checks"], fixture, reply, no_validate, env={"TF_PLUGIN_CACHE_DIR": cache})
        if skill_dir:
            g["expectations"].insert(0, {"id": "skill_triggered", "text": "the skill was used (triggered from its description)",
                                         "passed": triggered, "evidence": "Skill tool call or SKILL.md read in transcript"})
            n = sum(e["passed"] for e in g["expectations"])
            g["summary"] = {"passed": n, "failed": len(g["expectations"]) - n, "total": len(g["expectations"]),
                            "pass_rate": round(n / len(g["expectations"]), 3)}
        with open(os.path.join(run_dir, "grading.json"), "w") as f:
            json.dump(g, f, indent=2)
        return {"eval": ev["name"], "eval_id": ev["id"], "config": config, "run_dir": run_dir,
                "pass_rate": g["summary"]["pass_rate"], "passed": g["summary"]["passed"], "total": g["summary"]["total"],
                "skill_triggered": triggered if skill_dir else None,
                "failed": [e["id"] for e in g["expectations"] if not e["passed"]], **timing}
    finally:
        shutil.rmtree(work, ignore_errors=True)
        shutil.rmtree(cache, ignore_errors=True)


def skill_triggered(events):
    for e in events:
        if e.get("type") != "assistant":
            continue
        for c in (e.get("message") or {}).get("content") or []:
            if c.get("type") != "tool_use":
                continue
            inp = json.dumps(c.get("input") or {})
            if c.get("name") == "Skill" and SKILL_NAME in inp:
                return True
            if f"skills/{SKILL_NAME}/SKILL.md" in inp:
                return True
    return False


# --------------------------------------------------------------------------- aggregate


def stats(xs):
    xs = [x for x in xs if x is not None]
    if not xs:
        return {"mean": None, "stddev": None}
    return {"mean": round(statistics.mean(xs), 3), "stddev": round(statistics.stdev(xs), 3) if len(xs) > 1 else 0.0}


def aggregate(results, configs, meta):
    bench = {"metadata": meta, "configs": {}, "evals": {}}
    for c in configs:
        rs = [r for r in results if r["config"] == c]
        bench["configs"][c] = {"runs": len(rs), "pass_rate": stats([r["pass_rate"] for r in rs]),
                               "total_tokens": stats([r["total_tokens"] for r in rs]),
                               "duration_s": stats([r["total_duration_seconds"] for r in rs]),
                               "cost_usd": round(sum(r["total_cost_usd"] or 0 for r in rs), 2)}
    for name in sorted({r["eval"] for r in results}, key=lambda n: min(r["eval_id"] for r in results if r["eval"] == n)):
        bench["evals"][name] = {}
        for c in configs:
            rs = [r for r in results if r["eval"] == name and r["config"] == c]
            failed = sorted({f for r in rs for f in r["failed"]})
            bench["evals"][name][c] = {"pass_rate": stats([r["pass_rate"] for r in rs]), "failed_checks": failed,
                                       "errored_runs": sum(1 for r in rs if r["is_error"]),
                                       "total_tokens": stats([r["total_tokens"] for r in rs]),
                                       "duration_s": stats([r["total_duration_seconds"] for r in rs])}
    if "new" in bench["configs"] and "base" in bench["configs"]:
        n, b = bench["configs"]["new"], bench["configs"]["base"]
        bench["delta"] = {k: round((n[k]["mean"] or 0) - (b[k]["mean"] or 0), 3) for k in ("pass_rate", "total_tokens", "duration_s")}
    return bench


def markdown(bench):
    m = bench["metadata"]
    lines = ["## terraform-structure evals", "",
             f"`new` = {m['new']}, `base` = {m['baseline']}; {m['runs']} run(s) per eval; model {m['model'] or 'default'}.", "",
             "| config | pass rate | tokens | time (s) | cost (USD) |", "|---|---|---|---|---|"]
    for c, v in bench["configs"].items():
        lines.append(f"| {c} | {fmt(v['pass_rate'])} | {fmt(v['total_tokens'], 0)} | {fmt(v['duration_s'], 0)} | {v['cost_usd']} |")
    if "delta" in bench:
        d = bench["delta"]
        lines += ["", f"**Delta new − base:** pass rate {d['pass_rate']:+.3f}, tokens {d['total_tokens']:+,.0f}, time {d['duration_s']:+.0f} s"]
    lines += ["", "| eval | " + " | ".join(bench["configs"]) + " | failed checks |", "|---|" + "---|" * (len(bench["configs"]) + 1)]
    for name, per in bench["evals"].items():
        failed = "; ".join(f"{c}: {', '.join(v['failed_checks'])}" for c, v in per.items() if v["failed_checks"]) or "none"
        lines.append(f"| {name} | " + " | ".join(fmt(per[c]["pass_rate"]) for c in bench["configs"]) + f" | {failed} |")
    return "\n".join(lines) + "\n"


def fmt(s, digits=2):
    if s["mean"] is None:
        return "n/a"
    if digits == 0:
        return f"{s['mean']:,.0f} ± {s['stddev']:,.0f}"
    return f"{s['mean']:.2f} ± {s['stddev']:.2f}"


# --------------------------------------------------------------------------- main


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--skill", default=SKILL_ROOT, help="skill version to test as `new` (path or git ref); default: this checkout")
    ap.add_argument("--baseline", default="none", help="`none`, a git ref or a path; `skip` to run only `new`")
    ap.add_argument("--evals", help="comma-separated eval ids; default all")
    ap.add_argument("--runs", type=int, default=1, help="runs per eval and config")
    ap.add_argument("--jobs", type=int, default=4, help="runs in parallel")
    ap.add_argument("--model", help="model for claude -p; default: the CLI's default")
    ap.add_argument("--timeout", type=int, default=1800, help="seconds per run")
    ap.add_argument("--no-validate", action="store_true", help="skip terraform validate in grading")
    ap.add_argument("--out", default=os.path.join(HERE, "runs", dt.datetime.now().strftime("%Y%m%d-%H%M%S")))
    ap.add_argument("--gate", type=float, help="exit 1 if new pass rate < base pass rate - GATE")
    ap.add_argument("--min-pass-rate", type=float, help="exit 1 if new pass rate is below this")
    ap.add_argument("--save", action="store_true",
                    help="also write benchmark.{json,md} to evals/results/latest/ to commit with a PR (needs all evals and a git-ref baseline)")
    a = ap.parse_args()

    spec = json.load(open(os.path.join(HERE, "evals.json")))
    evals = spec["evals"]
    if a.evals:
        ids = {int(x) for x in a.evals.split(",")}
        evals = [e for e in evals if e["id"] in ids]

    if a.save and (a.evals or a.baseline in ("none", "skip") or os.path.isdir(a.baseline) or a.skill != SKILL_ROOT):
        sys.exit("--save records a PR's result: run all evals, for this checkout, against a git ref (--baseline origin/main)")

    tmp = tempfile.mkdtemp(prefix="tfs-skills-")
    configs = {"new": materialize(a.skill, os.path.join(tmp, "new"))}
    if a.baseline != "skip":
        configs["base"] = materialize(a.baseline, os.path.join(tmp, "base"))
    os.makedirs(a.out, exist_ok=True)
    log(f"{len(evals)} evals x {len(configs)} configs x {a.runs} runs -> {a.out}")

    jobs = []
    with cf.ThreadPoolExecutor(max_workers=a.jobs) as pool:
        for ev in evals:
            for c, skill_dir in configs.items():
                for k in range(1, a.runs + 1):
                    run_dir = os.path.join(a.out, ev["name"], c, f"run-{k}")
                    jobs.append(pool.submit(run_one, ev, spec["suffix"], c, skill_dir, run_dir, a.model, a.timeout, a.no_validate))
        results = []
        for f in cf.as_completed(jobs):
            r = f.result()
            results.append(r)
            log(f"{r['eval']}/{r['config']}: {r['passed']}/{r['total']} failed={r['failed']} "
                f"tokens={r['total_tokens']:,} {r['total_duration_seconds']:.0f}s")
    meta = {"new": a.skill if a.skill != SKILL_ROOT else "this checkout", "baseline": a.baseline, "runs": a.runs,
            "model": a.model, "evals": [e["name"] for e in evals], "date": dt.datetime.now().isoformat(timespec="seconds"),
            "new_skill_hash": content_hash(configs["new"], SKILL_PATHS) if configs["new"] else None,
            "base_skill_hash": content_hash(configs["base"], SKILL_PATHS) if configs.get("base") else None,
            "base_commit": git_commit(a.baseline) if a.baseline not in ("none", "skip") and not os.path.isdir(a.baseline) else None,
            "suite_hash": content_hash(SKILL_ROOT, SUITE_PATHS)}
    shutil.rmtree(tmp, ignore_errors=True)
    bench = aggregate(results, list(configs), meta)
    with open(os.path.join(a.out, "benchmark.json"), "w") as f:
        json.dump(bench, f, indent=2)
    md = markdown(bench)
    with open(os.path.join(a.out, "benchmark.md"), "w") as f:
        f.write(md)
    print(md)
    if a.save:
        os.makedirs(RESULTS, exist_ok=True)
        with open(os.path.join(RESULTS, "benchmark.json"), "w") as f:
            json.dump(bench, f, indent=2)
        with open(os.path.join(RESULTS, "benchmark.md"), "w") as f:
            f.write(md)
        log(f"saved to {os.path.relpath(RESULTS, SKILL_ROOT)}/: commit it with the PR and paste benchmark.md in the PR description")

    new = bench["configs"]["new"]["pass_rate"]["mean"] or 0
    if a.min_pass_rate is not None and new < a.min_pass_rate:
        log(f"FAIL: new pass rate {new} < {a.min_pass_rate}")
        sys.exit(1)
    if a.gate is not None and "base" in bench["configs"]:
        base = bench["configs"]["base"]["pass_rate"]["mean"] or 0
        if new < base - a.gate:
            log(f"FAIL: new pass rate {new} < base {base} - {a.gate}")
            sys.exit(1)


if __name__ == "__main__":
    main()
