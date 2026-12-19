#   ingress_nginx         ingress controller behind a Scaleway Load Balancer
#   cert_manager          TLS certificates for the ingresses (no issuer yet, see the module)
#   registry_pull_secret  imagePullSecret for the private registry, from Secret Manager
module "ingress_nginx" {
  source             = "../../../modules/ingress-nginx"
  context            = local.context
  chart_version      = "4.15.1"
  load_balancer_type = "LB-GP-M"
  replicas           = 2
}

module "cert_manager" {
  source        = "../../../modules/cert-manager"
  context       = local.context
  chart_version = "v1.22.0"
  replicas      = 2
}

module "registry_pull_secret" {
  source      = "../../../modules/registry-pull-secret"
  context     = local.context
  namespaces  = ["default"]
  secret_name = local.registry_pull_secret_name
}
