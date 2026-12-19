# Evals

These check that the skill makes Claude write Terraform the way the skill says. They also check whether a change to the skill makes the results better or worse.

## How it works

`evals.json` holds four tasks a real user would type. Each one has a fixture (an existing repo to start from) or starts empty, and lists the checks that grade the result:

| id | eval | starts from | tests |
|---|---|---|---|
| 1 | aws-new-client | empty | the full layout, the provider rule (Helm in its own layer), validate |
| 2 | scaleway-extend-platform-envs | `fixtures/scaleway-platform-envs` | extending a repo that already follows the skill: new env, provider bump in one place |
| 3 | azure-databricks | empty | the provider rule for Databricks, `rbac.tf` for grants and role assignments |
| 4 | scaleway-existing-environments-layout | `fixtures/scaleway-environments-layout` | a repo with its own layout (`environments/prod`): follow it, don't restructure |

`run_evals.py` runs each task through `claude -p`, once for each version of the skill:

- **`new`** is this checkout.
- **`base`** is `--baseline`: `none` for no skill, a git ref such as `origin/main`, or a path.

Each run starts in a fresh folder. The skill is installed there as a project skill, and Claude runs with `--setting-sources project`. That has two effects:

- **No personal setup:** your own skills, settings and hooks aren't loaded, so a run without the skill is a clean baseline.
- **Real triggering:** a run with the skill only uses it if its description triggers it, as in real use. Whether it triggered is graded too (`skill_triggered`).

`grade.py` scores each result with checks you can rerun. It reads the files with regular expressions and runs `terraform init -backend=false` plus `terraform validate` in every root. The grading files follow the `grading.json` format of the skill-creator plugin (`text`, `passed`, `evidence`).

## Running

```sh
# Does the skill help at all? (8 runs)
python3 evals/run_evals.py --baseline none

# Is my change at least as good as main?
python3 evals/run_evals.py --baseline origin/main --gate 0

# One eval, three runs each, to see how much the results vary
python3 evals/run_evals.py --evals 4 --runs 3 --baseline none

# The grader's own tests (no Claude needed)
python3 -m unittest discover -s evals/tests
```

You need `claude` (logged in, or with `ANTHROPIC_API_KEY` set), `terraform` and `python3` 3.10 or later. `terraform-docs` is optional. Results go to `evals/runs/<timestamp>/`, which git ignores:

- per run: `outputs/` (the repo it produced), `reply.txt`, `transcript.jsonl`, `timing.json` and `grading.json`;
- for the whole run: `benchmark.json` and `benchmark.md`.

A run takes 5 to 10 minutes and roughly 70–100k tokens. The runs go 4 at a time (`--jobs`).

## In CI

`.github/workflows/evals.yml` has two jobs:

- **`grader`**: runs the grader tests on every push. It's free.
- **`evals`**: on a pull request that changes `SKILL.md`, `references/` or `evals/`, it runs every eval for the PR's version against the base branch. It posts `benchmark.md` as a PR comment and fails when the PR's pass rate is lower than the base branch's (`--gate 0`). You can also start it by hand (`workflow_dispatch`) with a different baseline, set of evals, number of runs or model.

It needs an `ANTHROPIC_API_KEY` repository secret.

With one run per eval the results are noisy: a single failed check moves an eval by about 0.08. Before you trust a small difference, run again with `--runs 3`.

## Adding an eval

1. Add an entry to `evals.json` with the prompt, an optional `fixture` under `fixtures/` and the checks from `grade.py` that apply. Run `python3 evals/grade.py --help` and see `CHECKS` in the code.
2. If no existing check covers the rule, write a new `@check` function in `grade.py`.
3. Add a known-good and a known-bad output under `tests/golden/` with a test in `tests/test_grade.py`, so the grader is tested too. The output of a real run (`evals/runs/.../outputs`) makes a good golden.

The grader can't judge everything a person would look at: the quality of the comments, sensible names, whether the reply flags real risks. Read a few `outputs/` and `reply.txt` files by hand as well, especially after a big change to the skill.
