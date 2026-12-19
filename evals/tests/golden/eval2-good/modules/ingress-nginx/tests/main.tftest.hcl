mock_provider "kubernetes" {}
mock_provider "helm" {}

variables {
  context = {
    name_prefix = "acme-dev"
    env         = "dev"
    tags        = ["acme", "dev", "terraform"]
  }
  chart_version      = "4.15.1"
  load_balancer_type = "LB-S"
  replicas           = 1
}

run "release" {
  command = plan

  assert {
    condition     = helm_release.this.version == "4.15.1" && helm_release.this.namespace == "ingress-nginx"
    error_message = "The chart is pinned and installed in its own namespace."
  }

  assert {
    condition     = yamldecode(helm_release.this.values[0]).controller.service.annotations["service.beta.kubernetes.io/scw-loadbalancer-type"] == "LB-S"
    error_message = "The Load Balancer type comes from the env."
  }
}
