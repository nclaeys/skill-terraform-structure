# ---------------------------------------------------------------------------
# container-registry: one private Container Registry namespace per env.
#
# - Private: pulling needs an IAM API key. Scaleway has no node identity, so a consumer gets
#   its own IAM application with ContainerRegistryReadOnly (see modules/kapsule/rbac.tf).
# - Namespace names are unique per region across all of Scaleway, hence the name prefix.
# ---------------------------------------------------------------------------
resource "scaleway_registry_namespace" "this" {
  name        = var.context.name_prefix
  description = "Container images for ${var.context.name_prefix}"
  is_public   = false
}
