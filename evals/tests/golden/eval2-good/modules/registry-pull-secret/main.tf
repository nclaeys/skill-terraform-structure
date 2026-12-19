# ---------------------------------------------------------------------------
# registry-pull-secret: the imagePullSecret that lets pods pull from the env's private registry.
#
# - The IAM API key is created in platform (modules/kapsule/rbac.tf) and stored in Secret Manager
#   as a .dockerconfigjson. This module only reads it by name, so it never depends on platform's
#   state, and a key rotation there is picked up on the next apply here.
# - One Secret per namespace in var.namespaces; pods reference it with
#   imagePullSecrets: [{ name: registry-pull }].
# ---------------------------------------------------------------------------
data "scaleway_secret_version" "this" {
  secret_name = var.secret_name
  revision    = "latest_enabled"
}

resource "kubernetes_secret_v1" "this" {
  for_each = toset(var.namespaces)

  metadata {
    name      = "registry-pull"
    namespace = each.value
    labels    = { env = var.context.env, "app.kubernetes.io/managed-by" = "terraform" }
  }

  type = "kubernetes.io/dockerconfigjson"

  data = {
    ".dockerconfigjson" = base64decode(data.scaleway_secret_version.this.data)
  }
}
