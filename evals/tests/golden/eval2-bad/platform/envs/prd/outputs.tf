output "private_network_id" {
  description = "ID of the private network"
  value       = module.network.private_network_id
}

output "cluster_id" {
  description = "ID of the Kapsule cluster"
  value       = module.kapsule.cluster_id
}

output "registry_endpoint" {
  description = "Container Registry namespace endpoint"
  value       = module.registry.endpoint
}

output "registry_server" {
  description = "Container Registry host"
  value       = module.registry.server
}

output "registry_pull_secret_key" {
  description = "Read-only key the cluster uses to pull images"
  value       = module.registry.pull_secret_key
  sensitive   = true
}
