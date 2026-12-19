# ---------------------------------------------------------------------------
# ingress-nginx: the cluster's ingress controller behind one Scaleway Load Balancer.
#
# - Applied from kubernetes/envs/<env>, never from platform: it talks to the cluster.
# - The Scaleway cloud controller creates the Load Balancer from the Service annotations. With
#   delete_additional_resources = false on the cluster, the LB outlives a cluster destroy.
# - use-hostname makes the LB return a hostname, so pods in the cluster can reach their own
#   ingress (hairpin) without failing on the LB's proxy protocol.
# ---------------------------------------------------------------------------
resource "kubernetes_namespace_v1" "this" {
  metadata {
    name   = "ingress-nginx"
    labels = { env = var.context.env, "app.kubernetes.io/managed-by" = "terraform" }
  }
}

resource "helm_release" "this" {
  name       = "ingress-nginx"
  namespace  = kubernetes_namespace_v1.this.metadata[0].name
  repository = "https://kubernetes.github.io/ingress-nginx"
  chart      = "ingress-nginx"
  version    = var.chart_version

  values = [yamlencode({
    controller = {
      replicaCount = var.replicas
      ingressClassResource = {
        default = true
      }
      service = {
        externalTrafficPolicy = "Local"
        annotations = {
          "service.beta.kubernetes.io/scw-loadbalancer-type"              = var.load_balancer_type
          "service.beta.kubernetes.io/scw-loadbalancer-proxy-protocol-v2" = "true"
          "service.beta.kubernetes.io/scw-loadbalancer-use-hostname"      = "true"
        }
      }
      config = {
        use-proxy-protocol = "true"
      }
    }
  })]
}
