# kapsule: managed Kubernetes cluster on the env's private network, one autoscaled node pool.
resource "scaleway_k8s_cluster" "this" {
  name                        = "${var.context.name_prefix}-k8s"
  type                        = "kapsule"
  version                     = var.kubernetes_version
  cni                         = "cilium"
  private_network_id          = var.private_network_id
  delete_additional_resources = true
  tags                        = var.context.tags

  auto_upgrade {
    enable                        = true
    maintenance_window_start_hour = 3
    maintenance_window_day        = "sunday"
  }

  autoscaler_config {
    scale_down_delay_after_add = "10m"
  }
}

resource "scaleway_k8s_pool" "default" {
  cluster_id  = scaleway_k8s_cluster.this.id
  name        = "${var.context.name_prefix}-default"
  node_type   = var.node_type
  size        = var.min_size
  min_size    = var.min_size
  max_size    = var.max_size
  autoscaling = true
  autohealing = true
  tags        = var.context.tags

  lifecycle {
    # The autoscaler owns the actual size.
    ignore_changes = [size]
  }
}
