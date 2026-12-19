# ---------------------------------------------------------------------------
# cert-manager: issues TLS certificates for the cluster's ingresses.
#
# - Applied from kubernetes/envs/<env>, never from platform: it talks to the cluster.
# - The chart installs the CRDs (crds.enabled), so they upgrade with the chart.
# - No ClusterIssuer yet: a kubernetes_manifest for it fails to plan until the CRDs exist. Add it
#   as a Helm release or a second apply once the ACME e-mail and DNS/HTTP challenge are decided.
# ---------------------------------------------------------------------------
resource "kubernetes_namespace_v1" "this" {
  metadata {
    name   = "cert-manager"
    labels = { env = var.context.env, "app.kubernetes.io/managed-by" = "terraform" }
  }
}

resource "helm_release" "this" {
  name       = "cert-manager"
  namespace  = kubernetes_namespace_v1.this.metadata[0].name
  repository = "https://charts.jetstack.io"
  chart      = "cert-manager"
  version    = var.chart_version

  values = [yamlencode({
    crds = {
      enabled = true
      keep    = true
    }
    replicaCount = var.replicas
  })]
}
