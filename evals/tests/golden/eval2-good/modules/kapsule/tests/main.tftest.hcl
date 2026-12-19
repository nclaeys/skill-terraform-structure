mock_provider "scaleway" {}

variables {
  context = {
    name_prefix = "acme-dev"
    env         = "dev"
    tags        = ["acme", "dev", "terraform"]
  }
  kubernetes_version = "1.34"
  node_type          = "DEV1-M"
  pool_min_size      = 1
  pool_max_size      = 2
  private_network_id = "fr-par/11111111-1111-1111-1111-111111111111"
  project_id         = "22222222-2222-2222-2222-222222222222"
  registry_endpoint  = "rg.fr-par.scw.cloud/acme-dev"
}

run "cluster_and_pool" {
  command = plan

  assert {
    condition     = scaleway_k8s_cluster.this.name == "acme-dev-k8s"
    error_message = "Cluster name must follow the env prefix; kubernetes/envs/<env> looks it up by name."
  }

  assert {
    condition     = scaleway_k8s_cluster.this.delete_additional_resources == false
    error_message = "A cluster destroy must not delete volumes and load balancers."
  }

  assert {
    condition     = scaleway_k8s_pool.default.autoscaling && scaleway_k8s_pool.default.min_size == 1 && scaleway_k8s_pool.default.max_size == 2
    error_message = "The default pool autoscales between min and max."
  }
}

run "pull_access_is_read_only" {
  command = plan

  assert {
    condition     = one(scaleway_iam_policy.registry_pull.rule).permission_set_names == toset(["ContainerRegistryReadOnly"])
    error_message = "The cluster may only read from the registry."
  }

  assert {
    condition     = one(scaleway_iam_policy.registry_pull.rule).project_ids == tolist(["22222222-2222-2222-2222-222222222222"])
    error_message = "The pull policy is scoped to the registry's project."
  }
}

run "pool_needs_a_node" {
  command = plan

  variables {
    pool_min_size = 0
  }

  expect_failures = [var.pool_min_size]
}
