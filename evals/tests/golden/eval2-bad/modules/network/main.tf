# network: one private network per env, with a public gateway for egress.
resource "scaleway_vpc_private_network" "this" {
  name = "${var.context.name_prefix}-pn"
  tags = var.context.tags
}
