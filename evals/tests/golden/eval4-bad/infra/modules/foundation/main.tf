# foundation: what every app needs: the private network, the lake buckets and the registry.

resource "scaleway_vpc_private_network" "this" {
  name = "${var.name_prefix}-pn"
}

resource "scaleway_object_bucket" "lake" {
  for_each = toset(["raw", "cleaned", "master"])
  name     = "${var.name_prefix}-${each.key}"
}

resource "scaleway_registry_namespace" "this" {
  name      = var.name_prefix
  is_public = false
}
