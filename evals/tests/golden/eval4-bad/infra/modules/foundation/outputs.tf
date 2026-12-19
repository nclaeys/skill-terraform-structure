output "lake" {
  description = "The lake: its region and the bucket name of each zone"
  value = {
    region  = "fr-par"
    buckets = { for zone, b in scaleway_object_bucket.lake : zone => b.name }
  }
}

output "registry" {
  description = "The registry namespace endpoint"
  value = {
    endpoint = scaleway_registry_namespace.this.endpoint
  }
}

output "private_network_id" {
  description = "ID of the private network"
  value       = scaleway_vpc_private_network.this.id
}
