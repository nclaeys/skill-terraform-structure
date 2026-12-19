# registry: private Container Registry namespace, plus a read-only IAM application
# whose API key the cluster uses as image pull secret.
resource "scaleway_registry_namespace" "this" {
  name      = var.context.name_prefix
  is_public = false
}

resource "scaleway_iam_application" "pull" {
  name        = "${var.context.name_prefix}-registry-pull"
  description = "Pulls images from ${var.context.name_prefix} for the Kapsule nodes"
  tags        = var.context.tags
}

resource "scaleway_iam_policy" "pull" {
  name           = "${var.context.name_prefix}-registry-pull"
  application_id = scaleway_iam_application.pull.id
  tags           = var.context.tags

  rule {
    project_ids          = [var.project_id]
    permission_set_names = ["ContainerRegistryReadOnly"]
  }
}

resource "scaleway_iam_api_key" "pull" {
  application_id     = scaleway_iam_application.pull.id
  description        = "Image pull secret for ${var.context.name_prefix} Kapsule"
  default_project_id = var.project_id
}
