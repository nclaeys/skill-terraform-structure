output "cluster_id" {
  description = "ID of the Kapsule cluster"
  value       = scaleway_k8s_cluster.this.id
}

output "apiserver_url" {
  description = "URL of the Kubernetes API server"
  value       = scaleway_k8s_cluster.this.apiserver_url
}
