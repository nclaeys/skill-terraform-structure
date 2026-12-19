locals {
  context = {
    name_prefix = "acme-dev"
    env         = "dev"
    tags        = ["acme", "dev", "terraform"]
  }

  # Created in platform/envs/dev (outputs kapsule_cluster_name, registry_pull_secret_name).
  cluster_name              = "${local.context.name_prefix}-k8s"
  registry_pull_secret_name = "${local.context.name_prefix}-k8s-registry-pull"
}
