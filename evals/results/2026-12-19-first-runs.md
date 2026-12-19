# First runs, 19 December 2026 (before run_evals.py existed)

These are evals 1–3, run by hand with subagents and then re-scored with `grade.py`. Two things make them less clean than what `run_evals.py` does now:

- **Explicit skill:** the runs with the skill were told to read `SKILL.md`, so triggering wasn't tested.
- **Leaky baseline:** the runs without it could still see the skill's description in their list of skills.

The scores below leave out `reply_mentions` and `validates`; validate results are listed separately.

| eval | without skill | with skill v1 | with skill v2 |
|---|---|---|---|
| aws-new-client | 8/11 | 11/11 | 11/11 |
| scaleway-extend-platform-envs | 5/10 | 10/10 | 10/10 |
| azure-databricks | 4/11 | 11/11 | 11/11 |
| roots passing `terraform validate` | not run | 16/17 | 18/18 |

- **v1** is the first version of the skill.
- **v2** adds the validate step (init `-backend=false`, validate, test, terraform-docs) and the one-line `rbac.tf` for modules without access.

**What the runs without the skill missed:**
- `shared/versions.tf` and its symlinks;
- `rbac.tf`;
- the same modules in every env (the Scaleway run left the cluster out of a new `tst` env);
- no loose resources in env roots (resource groups ended up in Azure's env roots);
- the `<layer>/envs/<env>` layout (Azure used `envs/<env>/platform`).

Every run followed the provider rule.

**Cost:** the runs with the skill took 1.2–1.7x the tokens of the runs without it in v1, and up to 2.4x the time in v2, because of validate and test.

The outputs of the Scaleway run with skill v2 and the Scaleway and Azure runs without the skill are kept as golden outputs in `tests/golden/`.
