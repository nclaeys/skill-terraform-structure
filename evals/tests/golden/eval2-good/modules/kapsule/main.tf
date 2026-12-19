# ---------------------------------------------------------------------------
# kapsule: the env's Kubernetes cluster and its default node pool.
#
# - What runs on the cluster (ingress-nginx, cert-manager, the registry pull secret) is not here:
#   the kubernetes and helm providers talk to this cluster, so they live in kubernetes/envs/<env>.
# - Attached to the env's private network. Nodes keep their public IP for egress, because the
#   network module has no public gateway yet.
# - Minor version only (e.g. "1.34") so auto_upgrade can apply patch releases in the window.
# - delete_additional_resources = false: volumes and load balancers made by workloads survive a
#   cluster destroy, so data is never deleted by accident. Clean them up by hand.
# ---------------------------------------------------------------------------
resource "scaleway_k8s_cluster" "this" {
  name                        = "${var.context.name_prefix}-k8s"
  type                        = "kapsule"
  version                     = var.kubernetes_version
  cni                         = "cilium"
  private_network_id          = var.private_network_id
  delete_additional_resources = false
  tags                        = var.context.tags

  auto_upgrade {
    enable                        = true
    maintenance_window_day        = "sunday"
    maintenance_window_start_hour = 3
  }

  autoscaler_config {
    balance_similar_node_groups   = true
    ignore_daemonsets_utilization = true
  }
}

resource "scaleway_k8s_pool" "default" {
  cluster_id  = scaleway_k8s_cluster.this.id
  name        = "default"
  node_type   = var.node_type
  size        = var.pool_min_size
  min_size    = var.pool_min_size
  max_size    = var.pool_max_size
  autoscaling = true
  autohealing = true
  tags        = var.context.tags

  lifecycle {
    # the autoscaler owns the current size
    ignore_changes = [size]
  }
}
