#   network    private network and public gateway
#   postgres   managed PostgreSQL, private only
#   registry   private Container Registry namespace
#   kapsule    Kubernetes cluster, node pool and its registry pull key;
#              what runs on it is in kubernetes/envs/prd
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

module "registry" {
  source  = "../../../modules/container-registry"
  context = local.context
}

module "kapsule" {
  source             = "../../../modules/kapsule"
  context            = local.context
  kubernetes_version = "1.34"
  node_type          = "PRO2-S"
  pool_min_size      = 3
  pool_max_size      = 6
  private_network_id = module.network.private_network_id
  project_id         = var.project_id
  registry_endpoint  = module.registry.endpoint
}
