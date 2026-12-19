# The cluster's registry pull identity. Scaleway nodes have no identity of their own, so the
# cluster gets an IAM application with ContainerRegistryReadOnly on this project and an API key.
# The key is written to Secret Manager as a ready-to-use .dockerconfigjson; kubernetes/envs/<env>
# reads it by name and turns it into an imagePullSecret. The key also sits in this state.
resource "scaleway_iam_application" "registry_pull" {
  name        = "${var.context.name_prefix}-k8s-registry-pull"
  description = "Pulls images for the ${var.context.name_prefix}-k8s cluster"
  tags        = var.context.tags
}

resource "scaleway_iam_policy" "registry_pull" {
  name           = "${var.context.name_prefix}-k8s-registry-pull"
  description    = "Read-only Container Registry access for the ${var.context.name_prefix}-k8s cluster"
  application_id = scaleway_iam_application.registry_pull.id
  tags           = var.context.tags

  rule {
    project_ids          = [var.project_id]
    permission_set_names = ["ContainerRegistryReadOnly"]
  }
}

resource "scaleway_iam_api_key" "registry_pull" {
  application_id     = scaleway_iam_application.registry_pull.id
  default_project_id = var.project_id
  description        = "Registry pull key for the ${var.context.name_prefix}-k8s cluster"
}

locals {
  registry_host = split("/", var.registry_endpoint)[0]
}

resource "scaleway_secret" "registry_pull" {
  name        = "${var.context.name_prefix}-k8s-registry-pull"
  description = "dockerconfigjson for ${var.registry_endpoint}, read by kubernetes/envs/${var.context.env}"
  tags        = var.context.tags
}

resource "scaleway_secret_version" "registry_pull" {
  secret_id = scaleway_secret.registry_pull.id
  data = jsonencode({
    auths = {
      (local.registry_host) = {
        username = "nologin"
        password = scaleway_iam_api_key.registry_pull.secret_key
        auth     = base64encode("nologin:${scaleway_iam_api_key.registry_pull.secret_key}")
      }
    }
  })
}
