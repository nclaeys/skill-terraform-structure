locals {
  context = {
    name_prefix = "acme-test"
    env         = "test"
    tags        = ["acme", "test", "terraform"]
  }

  # Created in platform/envs/test (outputs kapsule_cluster_name, registry_pull_secret_name).
  cluster_name              = "${local.context.name_prefix}-k8s"
  registry_pull_secret_name = "${local.context.name_prefix}-k8s-registry-pull"
}
