output "private_network_id" {
  description = "ID of the private network"
  value       = module.network.private_network_id
}

output "registry_endpoint" {
  description = "Container Registry endpoint to push images to"
  value       = module.registry.endpoint
}

output "kapsule_cluster_name" {
  description = "Name of the Kapsule cluster, looked up by kubernetes/envs/<env>"
  value       = module.kapsule.cluster_name
}

output "registry_pull_secret_name" {
  description = "Secret Manager secret with the cluster's .dockerconfigjson, read by kubernetes/envs/<env>"
  value       = module.kapsule.registry_pull_secret_name
}
