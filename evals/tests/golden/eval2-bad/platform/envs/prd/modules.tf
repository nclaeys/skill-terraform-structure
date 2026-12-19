#   network   private network and public gateway
#   postgres  managed PostgreSQL, private only
#   kapsule   managed Kubernetes cluster on the private network
#   registry  private Container Registry namespace and the nodes' pull key
module "network" {
  source  = "../../../modules/network"
  context = local.context
}

module "postgres" {
  source             = "../../../modules/postgres"
  context            = local.context
  private_network_id = module.network.private_network_id
  node_type          = "DB-GP-XS"
}

module "kapsule" {
  source             = "../../../modules/kapsule"
  context            = local.context
  private_network_id = module.network.private_network_id
  kubernetes_version = "1.32"
  node_type          = "PRO2-S"
  min_size           = 3
  max_size           = 6
}

module "registry" {
  source     = "../../../modules/registry"
  context    = local.context
  project_id = var.project_id
}
