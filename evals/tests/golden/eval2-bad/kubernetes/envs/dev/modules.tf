#   cert-manager          TLS certificates
#   ingress-nginx         ingress controller behind a Scaleway load balancer
#   registry-pull-secret  pull secret for the private registry
module "cert_manager" {
  source        = "../../../modules/cert-manager"
  chart_version = "v1.18.2"
}

module "ingress_nginx" {
  source        = "../../../modules/ingress-nginx"
  chart_version = "4.13.0"
  replicas      = 1
}

module "registry_pull_secret" {
  source     = "../../../modules/registry-pull-secret"
  server     = data.terraform_remote_state.platform.outputs.registry_server
  secret_key = data.terraform_remote_state.platform.outputs.registry_pull_secret_key
  namespaces = ["default"]
}
