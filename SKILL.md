---
name: terraform-structure
description: Niels's (Dataminded) way of structuring Terraform/OpenTofu for any client and any cloud (Azure, AWS, GCP, Scaleway, Proxmox): a tiny bootstrap state, a platform layer with one thin root per environment (envs/dev, envs/test, envs/prd) that only calls modules, self-contained modules per component, and a separate state for every provider that talks to something Terraform created (Kubernetes, Helm, Keycloak, Postgres, Grafana...). Use whenever writing, generating, scaffolding, reviewing or restructuring Terraform: a new infra repo, a new environment, a new module, adding a Kubernetes cluster or the apps on it, configuring a provider, splitting a state, or a migration to another cloud. It takes precedence over terraform-style-guide and refactor-module for layout, state and module structure; use terraform-style-guide only for formatting and naming within a file.
---

# Terraform structure (gate test)

How I structure Terraform for client work. The goal is a set of small states that are boring to apply and safe to break. Keep blast radius small, keep each environment root readable on one screen, and when something breaks, make sure it can never take down the thing that manages it.

When the repo already has a structure, follow it, even where it differs from this skill. Point out the differences in your reply instead of reorganising unasked: moving resources between states is a state migration, not a refactor.

## The layout

```
terraform/                      (or infra/<cloud>/ when a repo spans clouds)
├── bootstrap/                  state backend only; applied once, by hand
├── platform/
│   └── envs/
│       ├── dev/                one root per environment: backend, providers, module calls
│       ├── test/
│       └── prd/
├── <configured-layer>/         only when a provider configures something platform created
│   └── envs/{dev,test,prd}/    e.g. kubernetes/, keycloak/, databases/
├── shared/
│   └── versions.tf             the one place provider versions are pinned; symlinked into every root
└── modules/
    ├── network/
    ├── postgres/
    └── <component>/            one module per component or app
```

Every directory under `envs/` and `bootstrap/` is a separate root module with its own state. Apply order is bootstrap, then platform, then each configured layer. Destroy in reverse order.

## Provider versions: pinned once, in shared/versions.tf

Every root uses the same version of each provider (aws, azurerm, scaleway, kubernetes...), and upgrading is a one-line change.

- **`shared/versions.tf` holds the only `terraform { required_version, required_providers }` block with real pins.** Pin exactly (`version = "= 6.14.0"`) or to a patch range (`"~> 6.14.0"`). It lists every provider used in any root. A module can have only one `required_providers` block, so a pin can't be split over several files. Listing a provider that a root doesn't use is harmless.
- **Symlink it into every root**: bootstrap, `platform/envs/*` and the configured layers (`ln -s ../../../shared/versions.tf versions.tf`). Edit `shared/versions.tf`, never the symlink. Committing a replaced symlink quietly un-shares that root.
- **Modules don't symlink it.** Their own `versions.tf` declares only `source` and a minimum (`version = ">= 6.0"`) for the providers they use. Terraform picks one version per provider for a root and all its modules, so the root's pin already decides which version every module runs on. Exact pins in modules would only mean editing every module on each upgrade.
- **Commit `.terraform.lock.hcl` in every root.** It records the exact version and checksums. Without it, a `~>` range drifts between colleagues and CI.
- **To upgrade**, change the pin in `shared/versions.tf`, then run `terraform init -upgrade` in every root and plan each one. Wrap that loop in a script or Make target (`make tf-upgrade`). If people work on macOS and Linux, run `terraform providers lock -platform=linux_amd64 -platform=darwin_arm64` so the lock files hold the checksums for both. Renovate can raise the pin and the lock files as one PR. Prefer that to bumping them by hand.
- On Windows, git needs `core.symlinks=true` (and developer mode) or the symlink becomes a text file. Say so in the README if the client's team uses Windows.

## bootstrap: as small as possible

Bootstrap creates only what the other states need before they can exist: the state store (a bucket with versioning, or a database), its access, and maybe the project, account or resource group it lives in. Nothing that changes often belongs here.

- Protect the state store with `lifecycle { prevent_destroy = true }` and turn on versioning or backups.
- The first apply runs with local state. Then migrate bootstrap's own state into the store it just created (`terraform init -migrate-state`) so the team shares it. Never commit local state or plan files, and git-ignore them.
- Write a short README with the one-time steps (who runs it, which secrets, the migrate command). Nobody remembers them a year later.

## platform/envs/<env>: thin roots

An environment root wires modules together and does nothing else. Someone should be able to read it and see what runs in that environment, with the differences between environments in plain sight.

An env root has a fixed set of files, and every env and every layer uses the same names, so you always know where to look:

| File | Holds |
|------|-------|
| `backend.tf` | the backend block, with this env's key, schema or prefix, plus state encryption if used |
| `providers.tf` | provider configuration for this env (account, subscription, region) |
| `versions.tf` | symlink to `shared/versions.tf`, never a file of its own |
| `main.tf` | the `locals` for this env: the shared `context` object passed to every module (name prefix, env, region, tags) and the env-specific values. Also the small glue that has to be in the root (see below) |
| `modules.tf` | the module calls, opening with a short comment that lists what each module is for |
| `variables.tf` | only what must come from outside: secrets (`TF_VAR_...`, `sensitive = true`) and values not known when the code is written |
| `outputs.tf` | what a later layer or an operator needs |

Rules:
- **Don't add files to an env root.** When you're tempted to add `dns.tf` or `monitoring.tf` to an env, the resources belong in a module (a new one or an existing one) that `modules.tf` calls. Only `moved`, `removed` and `import` blocks may go in a file of their own (`removed.tf`, `moved.tf`), and delete them once every env has been applied. If a different file really is needed, say why in your reply.
- **No bare resources in an env root.** The only exception is small glue in `main.tf`, such as a `random_password` passed into two modules. Keep it to a handful.
- **Env differences are explicit values** in `main.tf` locals or the module calls (`sku = "B1"` in dev, `"P1v3"` in prd). Don't spread them over a long list of variables with defaults.
- **Same modules in every env.** dev, test and prd call the same modules, with different arguments. A module that exists in only one env is a smell: say why in a comment.
- Other files that are identical in every env (often `providers.tf`) can be symlinked from `shared/` the same way as `versions.tf`.

## modules/: one component, everything it needs

A module is a component (`postgres`, `data-lake`, `ingest-api`, `orchestrator`) and holds everything about it: resources, access, secrets wiring, schedule, monitoring and alerts, tests. Adding or removing a component is then one module call.

Every module has the same files, so any module reads like the others:

```
modules/<component>/
├── main.tf           the component's resources and its locals, opening with the header comment
├── variables.tf      inputs; `context` first, then the rest alphabetically
├── outputs.tf        what other modules or a later layer need
├── versions.tf       required_providers: source and a >= minimum, no provider blocks
├── rbac.tf           identities, role assignments, IAM policies and grants for this component
├── README.md         generated with terraform-docs (`terraform-docs markdown table --output-file README.md .`)
└── tests/            *.tftest.hcl
```

- **Keep the standard names.** Add another file only for a clearly separate concern that would make `main.tf` hard to read, such as `monitoring.tf` (alerts and dashboards) or `network.tf`. Don't create one file per resource.
- **Access goes in `rbac.tf`, always.** Then a reviewer looking for "who can do what" opens one file in every module. If a module grants no access, `rbac.tf` holds a one-line comment saying where access to it is decided (for example, "security groups of the callers"). An empty answer is still an answer. Terraform reads only the `.tf` files at the top level of a module and ignores subfolders, so this is `rbac.tf` and not `auth/rbac.tf`.
- **Name module directories in kebab-case.** Name resources `this` or `main` when a module has only one of them.
- **`versions.tf` declares `required_providers` but never configures a provider.** Configuration comes from the root. A module with a `provider` block cannot be used with `for_each` or removed cleanly.
- **Give the module a header comment** that says what it is and why it is shaped this way: decisions, constraints, workarounds and links to ADRs or issues. Don't describe what the code already says.
- **Put tests in `tests/*.tftest.hcl`** next to the module, with mocked providers where possible, so modules can be tested without an account.
- Don't add semver, a registry or a module release process unless the client really shares modules across repos. Local `source = "../../../modules/x"` is the default.

## The provider rule: never configure a provider against something the same state creates

If state A creates a thing (a Kubernetes cluster, a Keycloak server, a Postgres server, a Grafana instance, a Vault), then the provider that **talks to** that thing (`kubernetes`, `helm`, `keycloak`, `postgresql`, `grafana`, `vault`) is configured in a **different** state B, one layer above.

Why: a provider whose configuration depends on resources in the same state breaks in exactly the moments you need Terraform most. On the first apply the endpoint is unknown, so the plan fails or the provider is configured with empty values. When the cluster is replaced or its credentials rotate, the provider refreshes against the old endpoint. When the cluster is down, every plan for the state that could fix it fails. A destroy can delete the cluster before the apps on it, and leave orphans and a state you have to repair by hand. Splitting costs one extra root and one extra apply, but the layer that manages the platform keeps working however broken the things on top of it are.

How:
- The lower layer creates the thing and outputs what is needed to reach it: endpoint, CA certificate, name, credentials reference.
- The upper layer (`kubernetes/envs/<env>`, `keycloak/envs/<env>`) reads it with the cloud's data source by name (`data "azurerm_kubernetes_cluster"`, `data "aws_eks_cluster"`), and configures its provider from that. That keeps it independent of the lower layer's state file. Use it when the name is a plain value you can write in the upper layer's `main.tf`. When the name is computed (a prefix plus a random suffix, or truncated to fit a length limit), read it from the lower layer's outputs with `data "terraform_remote_state"` instead. Rebuilding the name's logic in a second place breaks silently when one side changes.
- Never put secrets in plain outputs. Pass a reference such as a Key Vault or Secrets Manager entry when you can.
- The upper layer only configures. It never creates the infrastructure it runs on.

Example split for Kubernetes:

```
platform/envs/prd        azurerm: VNet, AKS cluster, node pools, ACR, Key Vault   -> outputs cluster name, RG
kubernetes/envs/prd      azurerm (data source) + kubernetes + helm:
                         namespaces, ingress controller, cert-manager, ArgoCD, workload identities
```

The same holds for a database server and its roles and databases (`postgresql` provider), an identity server and its realms and clients, and a monitoring stack and its dashboards. When you're unsure whether something needs its own layer, ask: "if this resource is broken or unreachable, can I still plan the state that repairs it?"

## When generating code

1. Find the layer: bootstrap (state only), platform (cloud resources), or a configured layer (a provider talking to something Terraform created).
2. Put the resources in a module (main.tf, variables.tf, outputs.tf, versions.tf, rbac.tf) and call it from `modules.tf` in each env root that needs it. Don't add files or resources to the root.
3. Check the provider rule for every new provider block.
4. A new provider or a version change goes in `shared/versions.tf`. A new root gets the `versions.tf` symlink, not a copy.
5. For a new environment, copy an existing env root (keep the symlinks as symlinks: `cp -P`), change the backend key and the values in `main.tf`, and change nothing else.
6. Format with the terraform-style-guide conventions (`terraform fmt`, `for_each` over `count`, a `type` and `description` on every variable, a `description` on every output).
7. Validate before you report back. In every root you created or changed, run `terraform init -backend=false` (it needs no state or credentials, only the provider downloads) and then `terraform validate`. Run `terraform test` in modules that have tests, and generate module READMEs with `terraform-docs` when it is installed. Fix what fails. A scaffold that only passes `fmt` still has type errors in it. If you cannot run these (no network, no terraform), say so plainly in your reply.
8. In your reply, list the apply order for any change that touches more than one state.

See `references/examples.md` for full file examples: a bootstrap, an env root, a module header and a layer split.
