mock_provider "kubernetes" {}

mock_provider "scaleway" {
  mock_data "scaleway_secret_version" {
    defaults = {
      # base64 of {"auths":{}}
      data = "eyJhdXRocyI6e319"
    }
  }
}

variables {
  context = {
    name_prefix = "acme-dev"
    env         = "dev"
    tags        = ["acme", "dev", "terraform"]
  }
  namespaces  = ["default", "apps"]
  secret_name = "acme-dev-k8s-registry-pull"
}

run "one_secret_per_namespace" {
  command = plan

  assert {
    condition     = length(kubernetes_secret_v1.this) == 2
    error_message = "Every listed namespace gets the pull secret."
  }

  assert {
    condition     = kubernetes_secret_v1.this["apps"].type == "kubernetes.io/dockerconfigjson"
    error_message = "The pull secret must be a dockerconfigjson secret."
  }
}
