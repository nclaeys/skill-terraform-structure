output "endpoint" {
  description = "Registry namespace endpoint, e.g. rg.fr-par.scw.cloud/<name>"
  value       = scaleway_registry_namespace.this.endpoint
}

output "server" {
  description = "Registry host to use in an image pull secret"
  value       = split("/", scaleway_registry_namespace.this.endpoint)[0]
}

output "pull_secret_key" {
  description = "Secret key of the read-only pull application"
  value       = scaleway_iam_api_key.pull.secret_key
  sensitive   = true
}
