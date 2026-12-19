# terraform-structure

A Claude Code skill for how I structure Terraform/OpenTofu, for any client and cloud:

- a tiny `bootstrap/` state that only creates the state store
- `platform/envs/{dev,test,prd}`: thin roots with a fixed file set that only call modules
- one self-contained module per component (`main.tf`, `variables.tf`, `outputs.tf`, `versions.tf`, `rbac.tf`, README, tests)
- provider versions pinned once in `shared/versions.tf`, symlinked into every root
- a separate state for every provider that talks to something Terraform created (Kubernetes, Helm, Databricks, Keycloak, Postgres...)

See [SKILL.md](SKILL.md) for the rules and [references/examples.md](references/examples.md) for examples.

## Install

```sh
git clone git@github.com:nclaeys/skill-terraform-structure.git ~/.claude/skills/terraform-structure
```

For one repo only, clone it into `.claude/skills/terraform-structure` in that repo instead.

## Evals

`evals/` runs four realistic tasks through `claude -p` with and without the skill (or against an older version), grades the Terraform it writes, and compares. CI runs them on every pull request that changes the skill. See [evals/README.md](evals/README.md).
