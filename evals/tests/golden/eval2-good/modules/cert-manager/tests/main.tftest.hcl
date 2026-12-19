mock_provider "kubernetes" {}
mock_provider "helm" {}

variables {
  context = {
    name_prefix = "acme-dev"
    env         = "dev"
    tags        = ["acme", "dev", "terraform"]
  }
  chart_version = "v1.22.0"
  replicas      = 1
}

run "release_installs_crds" {
  command = plan

  assert {
    condition     = yamldecode(helm_release.this.values[0]).crds.enabled == true
    error_message = "cert-manager must install its CRDs."
  }

  assert {
    condition     = helm_release.this.version == "v1.22.0"
    error_message = "The chart version is pinned."
  }
}
