# postgres: managed PostgreSQL 16, reachable only on the private network.
resource "scaleway_rdb_instance" "this" {
  name          = "${var.context.name_prefix}-pg"
  node_type     = var.node_type
  engine        = "PostgreSQL-16"
  is_ha_cluster = var.context.env == "prd"
  tags          = var.context.tags
  private_network {
    pn_id = var.private_network_id
  }
}
