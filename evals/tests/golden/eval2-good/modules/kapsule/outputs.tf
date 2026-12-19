output "cluster_id" {
  description = "ID of the Kapsule cluster"
  value       = scaleway_k8s_cluster.this.id
}

output "cluster_name" {
  description = "Name of the Kapsule cluster, looked up by kubernetes/envs/<env>"
  value       = scaleway_k8s_cluster.this.name
}

output "registry_pull_secret_name" {
  description = "Secret Manager secret holding the cluster's .dockerconfigjson, read by kubernetes/envs/<env>"
  value       = scaleway_secret.registry_pull.name
}
