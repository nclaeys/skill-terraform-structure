# registry-pull-secret: dockerconfigjson secret for the private registry, one per namespace.
# Pods reference it with imagePullSecrets: [{ name: <secret_name> }].
resource "kubernetes_secret_v1" "this" {
  for_each = toset(var.namespaces)

  metadata {
    name      = var.secret_name
    namespace = each.value
  }

  type = "kubernetes.io/dockerconfigjson"

  data = {
    ".dockerconfigjson" = jsonencode({
      auths = {
        (var.server) = {
          username = "nologin"
          password = var.secret_key
          auth     = base64encode("nologin:${var.secret_key}")
        }
      }
    })
  }
}
