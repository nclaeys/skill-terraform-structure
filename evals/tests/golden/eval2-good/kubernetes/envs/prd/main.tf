locals {
  context = {
    name_prefix = "acme-prd"
    env         = "prd"
    tags        = ["acme", "prd", "terraform"]
  }

  # Created in platform/envs/prd (outputs kapsule_cluster_name, registry_pull_secret_name).
  cluster_name              = "${local.context.name_prefix}-k8s"
  registry_pull_secret_name = "${local.context.name_prefix}-k8s-registry-pull"
}
