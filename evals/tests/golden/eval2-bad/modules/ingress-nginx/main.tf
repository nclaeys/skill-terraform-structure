# ingress-nginx: ingress controller behind a Scaleway load balancer.
resource "helm_release" "this" {
  name             = "ingress-nginx"
  repository       = "https://kubernetes.github.io/ingress-nginx"
  chart            = "ingress-nginx"
  version          = var.chart_version
  namespace        = "ingress-nginx"
  create_namespace = true

  values = [yamlencode({
    controller = {
      replicaCount = var.replicas
      service = {
        type = "LoadBalancer"
      }
    }
  })]
}
