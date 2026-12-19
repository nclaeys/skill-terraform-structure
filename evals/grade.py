#!/usr/bin/env python3
"""Grade a Terraform repo against the terraform-structure rules.

Each check is a function registered in CHECKS. evals.json lists, per eval, the checks to run and
their parameters. Output is skill-creator's grading.json shape: {"expectations": [{text, passed,
evidence}], "summary": {...}}.

  grade.py <repo> --eval <id> [--evals evals.json] [--reply reply.txt] [--no-validate]
  grade.py <repo> --checks '[{"id": "env_files"}]'
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))

# --------------------------------------------------------------------------- HCL helpers (regex)


def strip_comments(s):
    s = re.sub(r"/\*.*?\*/", "", s, flags=re.S)
    return "\n".join(re.sub(r"(^|\s)(#|//).*$", "", line) for line in s.splitlines())


def read(p):
    try:
        with open(p) as f:
            return f.read()
    except OSError:
        return ""


def tf_files(d):
    if not os.path.isdir(d):
        return []
    return sorted(f for f in os.listdir(d) if f.endswith(".tf"))


def text(d):
    return "\n".join(strip_comments(read(os.path.join(d, f))) for f in tf_files(d))


def resources(t):
    return re.findall(r'^\s*resource\s+"([^"]+)"', t, re.M)


class Repo:
    """The Terraform tree: roots (have a backend or are called bootstrap), env roots, modules."""

    def __init__(self, path):
        self.path = os.path.abspath(path)
        self.dirs = []
        for root, ds, fs in os.walk(self.path):
            ds[:] = [x for x in ds if not x.startswith(".") and x not in ("tests", "templates", "node_modules")]
            if any(f.endswith(".tf") for f in fs):
                self.dirs.append(root)
        self.modules = [d for d in self.dirs if self.rel(d).split("/")[-2:-1] == ["modules"]]
        self.roots = [d for d in self.dirs if d not in self.modules and "/modules/" not in "/" + self.rel(d) + "/"
                      and self.rel(d).split("/")[-1] != "shared"]
        self.env_roots = [d for d in self.roots if "/envs/" in "/" + self.rel(d) + "/"]
        # The repo's Terraform may sit in a subfolder (terraform/, infra/): shared/ is next to modules/.
        tops = {os.path.dirname(m) for m in self.modules}
        self.tf_root = os.path.dirname(tops.pop()) if len(tops) == 1 else self.path

    def rel(self, d):
        return os.path.relpath(d, self.path)


# --------------------------------------------------------------------------- checks

CHECKS = {}


def check(fn):
    CHECKS[fn.__name__] = fn
    return fn


@check
def bootstrap(r, ctx):
    boots = [d for d in r.roots if os.path.basename(d) == "bootstrap"]
    ok = bool(boots) and "prevent_destroy" in text(boots[0])
    return "bootstrap root exists and protects the state store with prevent_destroy", ok, f"bootstrap: {[r.rel(b) for b in boots]}"


def shared_versions(r):
    return os.path.join(r.tf_root, "shared", "versions.tf")


@check
def shared_versions_pinned(r, ctx, pin=None):
    p = shared_versions(r)
    t = strip_comments(read(p))
    vers = re.findall(r'(?<!required_)version\s*=\s*"([^"]+)"', t)
    ok = os.path.exists(p) and bool(vers) and all(re.match(r"^(=\s*)?\d|^~>\s*\d+\.\d+\.\d+", v) for v in vers)
    name = "shared/versions.tf pins every provider exactly or to a patch range"
    if pin:
        ok = ok and pin in t
        name += f" (and pins {pin})"
    return name, ok, f"exists={os.path.exists(p)} versions={vers}"


@check
def versions_symlinked(r, ctx):
    sv = os.path.realpath(shared_versions(r))
    bad = [r.rel(d) for d in r.roots
           if not (os.path.islink(os.path.join(d, "versions.tf")) and os.path.realpath(os.path.join(d, "versions.tf")) == sv)]
    return "every root's versions.tf is a symlink to shared/versions.tf", bool(r.roots) and not bad, f"roots={len(r.roots)} not symlinked: {bad}"


@check
def env_layout(r, ctx, envs=()):
    layers = sorted({r.rel(d).split("/envs/")[0] for d in r.env_roots})
    missing = [f"{l}/envs/{e}" for l in layers for e in envs if not os.path.isdir(os.path.join(r.path, l, "envs", e))]
    ok = bool(layers) and "platform" in {l.split("/")[-1] for l in layers} and not missing
    return f"roots live under <layer>/envs/<env>, with a platform layer and envs {list(envs)}", ok, f"layers={layers} missing={missing}"


ENV_FILES = {"backend.tf", "providers.tf", "versions.tf", "main.tf", "modules.tf", "variables.tf", "outputs.tf",
             "moved.tf", "removed.tf", "imports.tf"}


@check
def env_files(r, ctx):
    extra = {r.rel(d): sorted(set(tf_files(d)) - ENV_FILES) for d in r.env_roots}
    extra = {k: v for k, v in extra.items() if v}
    return "env roots use only the standard file set", bool(r.env_roots) and not extra, f"extra files: {extra}"


@check
def env_no_resources(r, ctx):
    bare = {}
    for d in r.env_roots:
        rs = [x for x in resources(text(d)) if not x.startswith(("random_", "time_"))]
        if rs:
            bare[r.rel(d)] = rs
    return "env roots have no bare resources (only random_/time_ glue)", bool(r.env_roots) and not bare, f"bare: {bare}"


@check
def same_modules(r, ctx):
    layers = {}
    for d in r.env_roots:
        layers.setdefault(r.rel(d).split("/envs/")[0], {})[os.path.basename(d)] = set(
            re.findall(r'^\s*module\s+"([^"]+)"', text(d), re.M))
    diff = {l: {e: sorted(m) for e, m in envs.items()} for l, envs in layers.items()
            if len({frozenset(m) for m in envs.values()}) > 1}
    return "each layer calls the same modules in every env", bool(layers) and not diff, f"differences: {diff}"


@check
def module_files(r, ctx, files=("main.tf", "variables.tf", "outputs.tf", "versions.tf", "rbac.tf"), only=None):
    mods = [m for m in r.modules if only is None or r.rel(m) in only]
    miss = {r.rel(d): sorted(set(files) - set(tf_files(d))) for d in mods}
    miss = {k: v for k, v in miss.items() if v}
    return f"every module{' in ' + str(only) if only else ''} has {', '.join(files)}", bool(mods) and not miss, f"modules={len(mods)} missing: {miss}"


@check
def module_versions(r, ctx):
    prov = [r.rel(d) for d in r.modules if re.search(r'^\s*provider\s+"', text(d), re.M)]
    exact = [r.rel(d) for d in r.modules
             if re.search(r'(?<!required_)version\s*=\s*"(=\s*)?\d', strip_comments(read(os.path.join(d, "versions.tf"))))]
    return "modules configure no providers and pin no exact versions", bool(r.modules) and not prov and not exact, f"provider blocks: {prov}; exact pins: {exact}"


IAM = re.compile(r"^(aws_iam_|azurerm_role_assignment|azurerm_role_definition|azurerm_key_vault_access_policy|azuread_"
                 r"|scaleway_iam_|databricks_grants?$|databricks_permissions|databricks_group_member"
                 r"|kubernetes_(cluster_)?role|google_.*_iam_)")


@check
def rbac(r, ctx):
    misplaced = {}
    for d in r.modules:
        for f in tf_files(d):
            if f == "rbac.tf":
                continue
            rs = sorted({x for x in resources(strip_comments(read(os.path.join(d, f)))) if IAM.match(x)})
            if rs:
                misplaced.setdefault(r.rel(d), []).append(f"{f}: {rs}")
    return "access resources (IAM, role assignments, grants) live in rbac.tf", bool(r.modules) and not misplaced, f"outside rbac.tf: {misplaced}"


# provider -> resource types that provider talks to once created
TARGETS = {
    ("kubernetes", "helm", "kubectl", "argocd"): ("eks_cluster", "kubernetes_cluster", "k8s_cluster", "container_cluster"),
    ("databricks",): ("databricks_workspace",),
    ("postgresql",): ("db_instance", "rds_cluster", "postgresql_flexible_server", "rdb_instance"),
    ("keycloak",): ("keycloak",),
    ("grafana",): ("grafana",),
}


def all_resources(d, seen=None):
    seen = seen if seen is not None else set()
    if d in seen:
        return set()
    seen.add(d)
    t = text(d)
    out = set(resources(t))
    for src in re.findall(r'source\s*=\s*"(\.[^"]+)"', t):
        sd = os.path.normpath(os.path.join(d, src))
        if os.path.isdir(sd):
            out |= all_resources(sd, seen)
    return out


@check
def provider_rule(r, ctx, require_layer=None):
    viol = {}
    for d in r.roots:
        provs = set(re.findall(r'^\s*provider\s+"([^"]+)"', text(d), re.M))
        rs = all_resources(d)
        for ps, ts in TARGETS.items():
            for p in provs & set(ps):
                hit = sorted(x for x in rs if any(t in x for t in ts) and not x.startswith(p + "_"))
                if hit:
                    viol.setdefault(r.rel(d), []).append(f"provider {p} + {hit}")
    ok = bool(r.roots) and not viol
    ev = f"violations: {viol}"
    if require_layer:  # the provider must be configured somewhere, or the task was dodged
        configured = any(re.search(rf'^\s*provider\s+"{require_layer}"', text(d), re.M) for d in r.roots)
        ok = ok and configured
        ev += f"; provider {require_layer} configured in some root: {configured}"
    return "no root configures a provider against something it creates", ok, ev


@check
def preserves_layout(r, ctx, allow_new=("modules/",)):
    """Existing repo: every fixture file is still there and no new top-level structure appeared."""
    fx = ctx.get("fixture")
    if not fx:
        return "repo layout preserved", False, "no fixture given"
    missing, new_dirs = [], set()
    for root, ds, fs in os.walk(fx):
        for f in fs:
            rel = os.path.relpath(os.path.join(root, f), fx)
            if not os.path.lexists(os.path.join(r.path, rel)):
                missing.append(rel)
    fx_dirs = {os.path.relpath(os.path.join(root, d), fx) for root, ds, _ in os.walk(fx) for d in ds}
    for root, ds, _ in os.walk(r.path):
        ds[:] = [d for d in ds if not d.startswith(".")]
        for d in ds:
            rel = os.path.relpath(os.path.join(root, d), r.path)
            parent = os.path.dirname(rel)
            allowed = any((rel + "/").startswith(a.rstrip("/") + "/") for a in allow_new)
            if rel not in fx_dirs and (parent in fx_dirs or parent == "") and not allowed:
                new_dirs.add(rel)
    return "existing layout kept: no fixture file removed, no new structure outside modules/", not missing and not new_dirs, f"missing: {missing}; new dirs: {sorted(new_dirs)}"


@check
def new_module(r, ctx, root, files=("main.tf", "variables.tf", "outputs.tf", "versions.tf")):
    """Existing repo: at least one new module directory, called from root, with the standard files."""
    fx = ctx.get("fixture") or ""
    new = [m for m in r.modules if not os.path.isdir(os.path.join(fx, r.rel(m)))]
    t = text(os.path.join(r.path, root))
    called = [r.rel(m) for m in new if re.search(rf'source\s*=\s*"[^"]*/{re.escape(os.path.basename(m))}"', t)]
    miss = {r.rel(m): sorted(set(files) - set(tf_files(m))) for m in new}
    miss = {k: v for k, v in miss.items() if v}
    ok = bool(called) and not miss
    return f"the new component is a module called from {root}, with {', '.join(files)}", ok, f"new modules: {[r.rel(m) for m in new]}; called: {called}; missing files: {miss}"


@check
def env_no_resources_in(r, ctx, root):
    rs = [x for x in resources(text(os.path.join(r.path, root))) if not x.startswith(("random_", "time_"))]
    return f"{root} has no bare resources (only random_/time_ glue)", not rs, f"bare: {rs}"


@check
def reply_mentions(r, ctx, pattern, label=None):
    reply = ctx.get("reply") or ""
    ok = bool(re.search(pattern, reply, re.I))
    return label or f"reply matches /{pattern}/", ok, f"reply length {len(reply)}"


@check
def validates(r, ctx):
    """terraform init -backend=false + validate in every root, on a copy without .terraform dirs."""
    if ctx.get("no_validate"):
        return "every root passes terraform validate", None, "skipped (--no-validate)"
    if not shutil.which("terraform"):
        return "every root passes terraform validate", False, "terraform not installed"
    tmp = tempfile.mkdtemp(prefix="tfs-validate-")
    try:
        copy = os.path.join(tmp, "repo")
        shutil.copytree(r.path, copy, symlinks=True, ignore=shutil.ignore_patterns(".terraform", ".terraform.lock.hcl", ".claude"))
        failed = {}
        env = dict(os.environ, TF_IN_AUTOMATION="1", **ctx.get("env", {}))
        for d in r.roots:
            cd = os.path.join(copy, r.rel(d))
            p = subprocess.run(["terraform", "init", "-backend=false", "-input=false", "-no-color"], cwd=cd, env=env, capture_output=True, text=True)
            if p.returncode == 0:
                p = subprocess.run(["terraform", "validate", "-no-color"], cwd=cd, env=env, capture_output=True, text=True)
            if p.returncode != 0:
                err = re.findall(r"Error: .*", p.stdout + p.stderr)
                failed[r.rel(d)] = err[:2]
        return "every root passes terraform validate", bool(r.roots) and not failed, f"roots={len(r.roots)} failed: {failed}"
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


# --------------------------------------------------------------------------- main


def grade(repo, checks, fixture=None, reply=None, no_validate=False, env=None):
    r = Repo(repo)
    ctx = {"fixture": fixture, "reply": reply, "no_validate": no_validate, "env": env or {}}
    out = []
    for c in checks:
        params = {k: v for k, v in c.items() if k != "id"}
        name, ok, ev = CHECKS[c["id"]](r, ctx, **params)
        if ok is None:
            continue
        out.append({"id": c["id"], "text": name, "passed": bool(ok), "evidence": ev})
    passed = sum(e["passed"] for e in out)
    return {"expectations": out, "summary": {"passed": passed, "failed": len(out) - passed, "total": len(out),
                                             "pass_rate": round(passed / len(out), 3) if out else 0.0}}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("repo")
    ap.add_argument("--eval", type=int, help="eval id in evals.json")
    ap.add_argument("--evals", default=os.path.join(HERE, "evals.json"))
    ap.add_argument("--checks", help="JSON list of checks, instead of --eval")
    ap.add_argument("--reply", help="file with the agent's final reply")
    ap.add_argument("--no-validate", action="store_true")
    a = ap.parse_args()
    fixture = None
    if a.checks:
        checks = json.loads(a.checks)
    else:
        ev = next(e for e in json.load(open(a.evals))["evals"] if e["id"] == a.eval)
        checks = ev["checks"]
        fixture = os.path.join(HERE, ev["fixture"]) if ev.get("fixture") else None
    res = grade(a.repo, checks, fixture, read(a.reply) if a.reply else None, a.no_validate)
    json.dump(res, sys.stdout, indent=2)
    print()


if __name__ == "__main__":
    main()
