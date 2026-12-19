#   network   private network and public gateway
#   postgres  managed PostgreSQL, private only
module "network" {
  source  = "../../../modules/network"
  context = local.context
}

module "postgres" {
  source             = "../../../modules/postgres"
  context            = local.context
  private_network_id = module.network.private_network_id
  node_type          = "DB-DEV-S"
}
