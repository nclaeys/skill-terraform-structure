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

## Pull requests: results required, no regression

`main` is protected: every change goes through a pull request, and two checks must pass before it can merge. Admins are included.

- **`grader`**: the grader's own tests (`evals/tests`).
- **`eval-report`** (`evals/check_pr.py`): if the PR changes `SKILL.md`, `references/` or the eval suite (`evals.json`, `grade.py`, `fixtures/`), the PR must contain eval results in `evals/results/latest/` that:
  - are for exactly this PR's skill and eval suite (the content hashes match),
  - compare with the skill as it is on `main` right now (the base hash matches),
  - cover every eval, with no run that ended in an error,
  - don't score worse than `main` overall (a drop in a single eval is shown as a warning).

No model runs in CI: you run the evals yourself and commit the results. The workflow for a change:

```sh
git switch -c my-change
# edit SKILL.md / references/
git fetch && git rebase origin/main
python3 evals/run_evals.py --baseline origin/main --save   # after your last change to the skill
git add evals/results/latest && git commit && git push
gh pr create --body-file evals/results/latest/benchmark.md
```

If `main` moves or you change the skill again, the hashes no longer match and the check fails until you rebase and rerun. The branch must be up to date with `main` before it can merge.

## Adding an eval

1. Add an entry to `evals.json` with the prompt, an optional `fixture` under `fixtures/` and the checks from `grade.py` that apply. Run `python3 evals/grade.py --help` and see `CHECKS` in the code.
2. If no existing check covers the rule, write a new `@check` function in `grade.py`.
3. Add a known-good and a known-bad output under `tests/golden/` with a test in `tests/test_grade.py`, so the grader is tested too. The output of a real run (`evals/runs/.../outputs`) makes a good golden.

The grader can't judge everything a person would look at: the quality of the comments, sensible names, whether the reply flags real risks. Read a few `outputs/` and `reply.txt` files by hand as well, especially after a big change to the skill.
